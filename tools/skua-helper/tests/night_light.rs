//! `skua-helper night-light` against a stand-in compositor.
//!
//! The stand-in is a small Wayland server (the server side of the library the
//! job itself uses) with one screen and gamma control, which refuses the
//! screen's gamma while "another program" holds it. The job runs as the real
//! program and reaches it through `WAYLAND_SOCKET`, an already open
//! connection, with `WAYLAND_DISPLAY` removed: no real screen is ever touched.

use std::io::{BufRead, BufReader, Write};
use std::os::fd::{AsRawFd, BorrowedFd, OwnedFd};
use std::os::unix::net::UnixStream;
use std::os::unix::process::CommandExt;
use std::process::{Child, ChildStdin, Command, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{mpsc, Arc, Mutex};
use std::thread::JoinHandle;
use std::time::{Duration, Instant};

use serde_json::{json, Value};
use wayland_backend::protocol::{Argument, Message};
use wayland_backend::server::{
    Backend, ClientId, GlobalHandler, GlobalId, Handle, ObjectData, ObjectId,
};
use wayland_backend::smallvec::smallvec;
use wayland_client::protocol::wl_output::WlOutput;
use wayland_client::Proxy;
use wayland_protocols_wlr::gamma_control::v1::client::zwlr_gamma_control_manager_v1::ZwlrGammaControlManagerV1;

/// Entries per ramp of the stand-in's screen.
const RAMP_SIZE: u32 = 256;

// ── The stand-in compositor ────────────────────────────────────────────────

#[derive(Default)]
struct State {
    /// Another program holds the screen's gamma: every ask is refused.
    held: bool,
    /// When the job asked for the screen's gamma control, each time.
    asks: Vec<Instant>,
    /// The size in bytes of every gamma table the job set.
    tables: Vec<u64>,
}

#[derive(Clone, Copy)]
enum Role {
    Output,
    Manager,
    Control,
}

struct Object {
    role: Role,
    state: Arc<Mutex<State>>,
}

impl ObjectData<()> for Object {
    fn request(
        self: Arc<Self>,
        handle: &Handle,
        _: &mut (),
        _: ClientId,
        msg: Message<ObjectId, OwnedFd>,
    ) -> Option<Arc<dyn ObjectData<()>>> {
        let mut args = msg.args.into_iter();
        match (self.role, msg.opcode) {
            // get_gamma_control: answered at once, as a real compositor does,
            // with the ramp size or "failed".
            (Role::Manager, 0) => {
                let Some(Argument::NewId(control)) = args.next() else {
                    panic!("get_gamma_control without an id")
                };
                let held = {
                    let mut state = self.state.lock().unwrap();
                    state.asks.push(Instant::now());
                    state.held
                };
                let (opcode, args) = if held {
                    (1, smallvec![])
                } else {
                    (0, smallvec![Argument::Uint(RAMP_SIZE)])
                };
                handle
                    .send_event(Message {
                        sender_id: control,
                        opcode,
                        args,
                    })
                    .unwrap();
                Some(Arc::new(Object {
                    role: Role::Control,
                    state: Arc::clone(&self.state),
                }))
            }
            // set_gamma
            (Role::Control, 0) => {
                let Some(Argument::Fd(table)) = args.next() else {
                    panic!("set_gamma without a file")
                };
                let size = std::fs::File::from(table).metadata().unwrap().len();
                self.state.lock().unwrap().tables.push(size);
                None
            }
            _ => None,
        }
    }

    fn destroyed(self: Arc<Self>, _: &Handle, _: &mut (), _: ClientId, _: ObjectId) {}
}

impl GlobalHandler<()> for Object {
    fn bind(
        self: Arc<Self>,
        _: &Handle,
        _: &mut (),
        _: ClientId,
        _: GlobalId,
        _: ObjectId,
    ) -> Arc<dyn ObjectData<()>> {
        self
    }
}

struct Compositor {
    state: Arc<Mutex<State>>,
    handle: Handle,
    stop: Arc<AtomicBool>,
    thread: Option<JoinHandle<()>>,
}

impl Compositor {
    /// A compositor with one screen (a version 1 wl_output, so it has no
    /// name) and gamma control.
    fn new() -> Compositor {
        let mut backend = Backend::<()>::new().unwrap();
        let handle = backend.handle();
        let state = Arc::new(Mutex::new(State::default()));
        for (interface, role) in [
            (WlOutput::interface(), Role::Output),
            (ZwlrGammaControlManagerV1::interface(), Role::Manager),
        ] {
            let global = Arc::new(Object {
                role,
                state: Arc::clone(&state),
            });
            handle.create_global::<()>(interface, 1, global);
        }
        let stop = Arc::new(AtomicBool::new(false));
        let stopped = Arc::clone(&stop);
        let thread = std::thread::spawn(move || {
            while !stopped.load(Ordering::Relaxed) {
                let _ = backend.dispatch_all_clients(&mut ());
                let _ = backend.flush(None);
                std::thread::sleep(Duration::from_millis(2));
            }
        });
        Compositor {
            state,
            handle,
            stop,
            thread: Some(thread),
        }
    }

    /// Another program takes the screen's gamma, or quits.
    fn hold(&self, held: bool) {
        self.state.lock().unwrap().held = held;
    }

    fn asks(&self) -> Vec<Instant> {
        self.state.lock().unwrap().asks.clone()
    }

    /// The gamma tables set so far, once the job has set `count` of them.
    fn tables(&self, count: usize) -> Vec<u64> {
        let asked = Instant::now();
        loop {
            let tables = self.state.lock().unwrap().tables.clone();
            if tables.len() >= count || asked.elapsed() > Duration::from_secs(5) {
                return tables;
            }
            std::thread::sleep(Duration::from_millis(5));
        }
    }
}

impl Drop for Compositor {
    fn drop(&mut self) {
        self.stop.store(true, Ordering::Relaxed);
        if let Some(thread) = self.thread.take() {
            let _ = thread.join();
        }
    }
}

// ── The job ────────────────────────────────────────────────────────────────

struct Job {
    child: Child,
    stdin: Option<ChildStdin>,
    lines: mpsc::Receiver<Value>,
}

impl Job {
    fn start(compositor: &mut Compositor, runtime_dir: &std::path::Path) -> Job {
        let (ours, theirs) = UnixStream::pair().unwrap();
        compositor.handle.insert_client(ours, Arc::new(())).unwrap();
        let socket = theirs.as_raw_fd();
        let mut command = Command::new(env!("CARGO_BIN_EXE_skua-helper"));
        command
            .arg("night-light")
            .env_remove("WAYLAND_DISPLAY")
            .env("WAYLAND_SOCKET", socket.to_string())
            .env("XDG_RUNTIME_DIR", runtime_dir)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped());
        // SAFETY: only an fcntl between fork and exec, which is safe there.
        unsafe {
            command.pre_exec(move || {
                // The connection has to survive exec in the job.
                let socket = BorrowedFd::borrow_raw(socket);
                rustix::io::fcntl_setfd(socket, rustix::io::FdFlags::empty())?;
                Ok(())
            });
        }
        let mut child = command.spawn().unwrap();
        drop(theirs);
        let stdout = child.stdout.take().unwrap();
        let (sender, lines) = mpsc::channel();
        std::thread::spawn(move || {
            for line in BufReader::new(stdout).lines() {
                let Ok(line) = line else { break };
                let value: Value = serde_json::from_str(&line).expect("a JSON line");
                if sender.send(value).is_err() {
                    break;
                }
            }
        });
        let stdin = child.stdin.take();
        let job = Job {
            child,
            stdin,
            lines,
        };
        job.expect("hello", Duration::from_secs(5));
        job
    }

    fn send(&mut self, command: Value) {
        let stdin = self.stdin.as_mut().unwrap();
        writeln!(stdin, "{command}").unwrap();
        stdin.flush().unwrap();
    }

    /// The next line, which must be this event and come within `wait`.
    fn expect(&self, event: &str, wait: Duration) -> Value {
        let line = self
            .lines
            .recv_timeout(wait)
            .unwrap_or_else(|_| panic!("no {event:?} line"));
        assert_eq!(line["event"], event, "expected {event:?}, got {line}");
        line
    }

    /// No line for `wait`.
    fn quiet(&self, wait: Duration) {
        if let Ok(line) = self.lines.recv_timeout(wait) {
            panic!("unexpected line {line}");
        }
    }

    /// Closes stdin, as the bar does, and returns the exit status.
    fn end(mut self) -> Option<i32> {
        drop(self.stdin.take());
        let started = Instant::now();
        while started.elapsed() < Duration::from_secs(5) {
            if let Some(status) = self.child.try_wait().unwrap() {
                return status.code();
            }
            std::thread::sleep(Duration::from_millis(10));
        }
        let _ = self.child.kill();
        panic!("the job did not end when stdin closed");
    }
}

impl Drop for Job {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

// ── Tests ──────────────────────────────────────────────────────────────────

#[test]
fn a_refused_screen_warms_once_the_other_program_quits() {
    let runtime_dir = tempfile::tempdir().unwrap();
    let mut compositor = Compositor::new();
    compositor.hold(true);
    let mut job = Job::start(&mut compositor, runtime_dir.path());
    let refused = json!([{"name": null, "state": "refused"}]);

    let state = job.expect("state", Duration::from_secs(5));
    assert_eq!(state["temperature"], Value::Null);
    assert_eq!(state["outputs"], refused);
    job.send(json!({"temperature": 4000}));
    let state = job.expect("state", Duration::from_secs(5));
    assert_eq!(state["temperature"], 4000);
    assert_eq!(state["outputs"], refused);

    // A second later it asks again and is refused again, which changes
    // nothing on the line.
    job.quiet(Duration::from_millis(1500));
    assert_eq!(compositor.asks().len(), 2);

    // The other program quits: the next ask, two seconds after the last one,
    // gets the screen, and it is set to the temperature.
    compositor.hold(false);
    let state = job.expect("state", Duration::from_secs(5));
    assert_eq!(state["temperature"], 4000);
    assert_eq!(
        state["outputs"],
        json!([{"name": null, "state": "applied"}])
    );
    let table = u64::from(RAMP_SIZE) * 3 * 2;
    assert_eq!(compositor.tables(1), [table]);
    let asks = compositor.asks();
    assert_eq!(asks.len(), 3);
    // Less and less often, never in a loop (the stand-in answers within a
    // few milliseconds, which the margins allow for).
    assert!(asks[1] - asks[0] >= Duration::from_millis(950));
    assert!(asks[2] - asks[1] >= Duration::from_millis(1950));

    // A screen it holds is not asked for again.
    job.quiet(Duration::from_millis(1500));
    assert_eq!(compositor.asks().len(), 3);
    assert_eq!(job.end(), Some(0));
}

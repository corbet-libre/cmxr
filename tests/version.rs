// The release run checks a built `cmxrctl` by its version answer; the answer needs no session bus.

use std::process::Command;

#[test]
fn cmxrctl_names_its_version_without_a_bus() {
    let output = Command::new(env!("CARGO_BIN_EXE_cmxrctl"))
        .arg("--version")
        .env_remove("DBUS_SESSION_BUS_ADDRESS")
        .output()
        .expect("run cmxrctl");
    assert!(output.status.success());
    assert_eq!(
        String::from_utf8_lossy(&output.stdout),
        format!("cmxrctl {}\n", env!("CARGO_PKG_VERSION"))
    );
}

"""生成公开、无依赖的模拟项目，只验证构建链路。"""
import os
from pathlib import Path

root = Path(os.environ["RUNNER_TEMP"]) / "input"
files = {
    "LICENSE": "Synthetic CI fixture only",
    "frontend/package.json": '{"version":"0.0.0","scripts":{"build":"mkdir dist && cp index.html dist/"}}',
    "frontend/pnpm-lock.yaml": "lockfileVersion: '9.0'\nimporters:\n  .: {}\n",
    "frontend/index.html": '<script src="/assets/fixture.js"></script>',
    "backend/Cargo.toml": '[package]\nname="neweratv-server"\nversion="0.0.0"\nedition="2021"\n',
    "backend/Cargo.lock": 'version = 4\n[[package]]\nname="neweratv-server"\nversion="0.0.0"\n',
    "release-notes/v0.0.0.md": "fixture",
    "backend/src/main.rs": r'''
use std::{io::{Read, Write}, net::{TcpListener, TcpStream}};
fn main() {
    TcpStream::connect("db:5432").unwrap();
    for conn in TcpListener::bind("0.0.0.0:8080").unwrap().incoming() {
        let mut stream = conn.unwrap();
        let mut buf = [0u8; 2048];
        let n = stream.read(&mut buf).unwrap();
        let body = if buf[..n].starts_with(b"GET /login ") {
            include_str!("../../frontend/dist/index.html")
        } else { r#"{"Version":"0.0.0"}"# };
        write!(stream, "HTTP/1.1 200 OK\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}",body.len(),body).unwrap();
    }
}
'''
}
for name, content in files.items():
    path = root / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content)

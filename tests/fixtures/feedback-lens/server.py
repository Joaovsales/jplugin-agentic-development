"""server.py <port> <stop file> — a listener that ends when the stop file appears, or after 60 s."""
import os
import socket
import sys
import time

with socket.create_server(("127.0.0.1", int(sys.argv[1]))) as listener:
    listener.settimeout(0.2)
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline and not os.path.exists(sys.argv[2]):
        try:
            listener.accept()[0].close()
        except socket.timeout:
            pass

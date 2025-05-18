import socket
import sys

HOST = "ib-gateway.us-central1-c.c.veloxly.internal"
PORT = 4004

def test_connect(host, port):
    try:
        print(f"Attempting to connect to {host}:{port} ...")
        s = socket.create_connection((host, port), timeout=5)
        print(f"SUCCESS: Connected to {host}:{port}")
        s.close()
    except Exception as e:
        print(f"FAILED: Could not connect to {host}:{port}")
        print(f"Error: {e}")

if __name__ == "__main__":
    host = sys.argv[1] if len(sys.argv) > 1 else HOST
    port = int(sys.argv[2]) if len(sys.argv) > 2 else PORT
    test_connect(host, port)

from flask import Flask, jsonify
from prometheus_client import Counter, Histogram, Gauge, generate_latest, CONTENT_TYPE_LATEST
import time, random

app = Flask(__name__)

TCP_CONN = Gauge('tcp_connections_active', 'Active TCP connections')
REQUEST_COUNT = Counter('http_requests_total', 'Total requests', ['method', 'endpoint', 'status'])
REQUEST_LATENCY = Histogram('http_request_duration_seconds', 'Request latency', ['endpoint'])
ERROR_COUNT = Counter('http_errors_total', 'Total errors', ['endpoint', 'type'])
SLOW_COUNT = Counter('slow_requests_total', 'Slow requests >200ms', ['endpoint'])

@app.before_request
def track_conn():
    TCP_CONN.inc()

@app.after_request
def untrack_conn(response):
    TCP_CONN.dec()
    return response

@app.route('/')
def home():
    d = random.uniform(0.01, 0.08)
    time.sleep(d)
    REQUEST_COUNT.labels('GET', '/', '200').inc()
    REQUEST_LATENCY.labels('/').observe(d)
    return jsonify({"status": "ok"})

@app.route('/api/data')
def api_data():
    d = random.uniform(0.03, 0.25)
    time.sleep(d)
    REQUEST_COUNT.labels('GET', '/api/data', '200').inc()
    REQUEST_LATENCY.labels('/api/data').observe(d)
    if d > 0.2:
        SLOW_COUNT.labels('/api/data').inc()
    return jsonify({"data": [1,2,3]})

@app.route('/api/slow')
def api_slow():
    d = random.uniform(0.2, 0.6)
    time.sleep(d)
    REQUEST_COUNT.labels('GET', '/api/slow', '200').inc()
    REQUEST_LATENCY.labels('/api/slow').observe(d)
    SLOW_COUNT.labels('/api/slow').inc()
    return jsonify({"slow": "done", "ms": d*1000})

@app.route('/api/error')
def api_error():
    r = random.random()
    if r < 0.6:
        REQUEST_COUNT.labels('GET', '/api/error', '500').inc()
        ERROR_COUNT.labels('/api/error', 'internal_error').inc()
        return jsonify({"error": "db timeout"}), 500
    else:
        REQUEST_COUNT.labels('GET', '/api/error', '400').inc()
        ERROR_COUNT.labels('/api/error', 'bad_request').inc()
        return jsonify({"error": "bad request"}), 400

@app.route('/metrics')
def metrics():
    return generate_latest(), 200, {'Content-Type': CONTENT_TYPE_LATEST}

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=8000)

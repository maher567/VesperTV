"""Test-only local clock and revocation controls on stdin, never on HTTP."""
import sys
from datetime import timedelta
from threading import Thread
from adapter import START, ROLES, server

now = START - timedelta(days=2)
events = []
with server(lambda: now, events.append) as app:
    local = f'http://127.0.0.1:{app.server_port}'
    app.adapter.request('POST', '/editor/schedule', 'Bearer fixture-edit', local)
    worker = Thread(target=app.serve_forever, args=(0.02,))
    worker.start()
    print(app.server_port, flush=True)
    try:
        for command in sys.stdin:
            phase = command.strip()
            if phase == 'stop':
                break
            if phase == 'before':
                now = START - timedelta(seconds=1)
            elif phase == 'release':
                now = START
            elif phase == 'revoke':
                ROLES.pop('Bearer fixture-watch')
            elif phase == 'audit':
                assert [e['action'] for e in events] == (
                    ['schedule-e2', 'manifest', 'catalog'] +
                    ['manifest', 'catalog', 'meta'] * 2 + ['read'])
                assert events[-1]['status'] == 403
            else:
                raise ValueError('Unexpected phase')
            print(phase, flush=True)
    finally:
        app.shutdown()
        worker.join()

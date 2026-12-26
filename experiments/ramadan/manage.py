# SPDX-License-Identifier: GPL-3.0-only
import os
import sys
from wsgiref.simple_server import make_server, WSGIRequestHandler

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "cms.settings")
os.umask(0o077)


class Quiet(WSGIRequestHandler):
    def log_message(self, *args):
        pass  # Never echo query strings or headers.


if __name__ == "__main__":
    from django.core.management import execute_from_command_line
    from django.core.wsgi import get_wsgi_application
    from django.contrib.staticfiles.handlers import StaticFilesHandler

    if sys.argv[1:] == ["serve"]:
        port = int(os.getenv("R27_PORT", "8765"))
        with make_server("127.0.0.1", port, StaticFilesHandler(get_wsgi_application()),
                         handler_class=Quiet) as server:
            print(server.server_port, flush=True)
            server.serve_forever()
    elif sys.argv[1:2] == ["runserver"]:
        sys.exit("Use serve (loopback only)")
    else:
        execute_from_command_line(sys.argv)

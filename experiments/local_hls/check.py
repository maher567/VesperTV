"""Generate and decode a short, growing local HLS event. Standard library only."""
import json
import os
import subprocess as sp
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from time import monotonic
from urllib.parse import urlsplit

FF = ['ffmpeg', '-nostdin', '-hide_banner', '-loglevel', 'error']
FPS = 12
SECONDS = 6
ROOT = Path(__file__).resolve().parents[2]
ENV = {k: v for k, v in os.environ.items() if not k.lower().endswith('_proxy')}


def generate(folder):
    master = ['#EXTM3U', '#EXT-X-VERSION:3']
    for tag, size, rate in [('high', '640x360', '600k'), ('low', '320x180', '200k')]:
        sp.run(FF + ['-f', 'lavfi', '-i', f'testsrc2=size={size}:rate={FPS}',
                     '-t', str(SECONDS), '-c:v', 'libx264', '-preset', 'veryfast',
                     '-threads', '1', '-g', str(FPS), '-sc_threshold', '0',
                     '-bf', '0', '-b:v', rate, '-f', 'hls', '-hls_time', '1',
                     '-hls_list_size', '0', f'{tag}.m3u8'], cwd=folder, check=True)
        info = sp.check_output(['ffprobe', '-v', 'error', '-select_streams', 'v:0',
                                '-count_frames', '-show_entries',
                                'stream=codec_name,width,height,nb_read_frames',
                                '-of', 'json', f'{tag}.m3u8'], cwd=folder)
        video = json.loads(info)['streams'][0]
        assert video['codec_name'] == 'h264'
        assert f"{video['width']}x{video['height']}" == size
        assert int(video['nb_read_frames']) == FPS * SECONDS
        print(tag, video, flush=True)
        peak = max((folder / f'{tag}{i}.ts').stat().st_size * 8 for i in range(SECONDS))
        master += [f'#EXT-X-STREAM-INF:BANDWIDTH={peak},RESOLUTION={size}', f'{tag}.m3u8']
    return ('\n'.join(master) + '\n').encode()


def check(folder):
    master = generate(folder)
    start = drop = retry = None
    served = []

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_GET(self):
            nonlocal start, drop, retry
            name = urlsplit(self.path).path[1:]
            if name == 'master.m3u8':
                body = master
            elif name in ('high.m3u8', 'low.m3u8'):
                if start is None:
                    start = monotonic()
                count = min(SECONDS, 3 + int(monotonic() - start))
                rows = ['#EXTM3U', '#EXT-X-VERSION:3', '#EXT-X-TARGETDURATION:1',
                        '#EXT-X-MEDIA-SEQUENCE:0', '#EXT-X-PLAYLIST-TYPE:EVENT']
                for i in range(count):
                    rows += ['#EXTINF:1.0,', f'{name[:-5]}{i}.ts']
                if count == SECONDS:
                    rows.append('#EXT-X-ENDLIST')
                body = ('\n'.join(rows) + '\n').encode()
            elif name in {f'{v}{i}.ts' for v in ('high', 'low') for i in range(SECONDS)}:
                if name == 'high4.ts':
                    if drop is None:
                        drop = monotonic()
                        self.close_connection = True
                        return  # close once before sending any HTTP response
                    retry = monotonic()
                served.append(name)
                body = (folder / name).read_bytes()
            else:
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header('Content-Type', 'video/mp2t' if name.endswith('.ts')
                             else 'application/vnd.apple.mpegurl')
            self.send_header('Content-Length', str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    with HTTPServer(('127.0.0.1', 0), Handler) as httpd:
        url = f'http://127.0.0.1:{httpd.server_port}/master.m3u8?output_format=hls'
        sp.run(['flutter', 'test', '--no-pub', '-r', 'expanded',
                f'--dart-define=LOCAL_MASTER={url}', 'experiments/local_hls/route_test.dart'],
               cwd=ROOT, check=True)
        worker = threading.Thread(target=httpd.serve_forever, args=(0.05,), daemon=True)
        worker.start()
        try:
            before = monotonic()
            with sp.Popen(FF + ['-protocol_whitelist', 'http,tcp,crypto',
                                '-live_start_index', '0', '-seg_max_retry', '1',
                                '-analyzeduration', '350000', '-probesize', '65536',
                                '-threads', '1', '-i', url, '-map', '0:v:0',
                                '-vf', 'scale=64:36', '-threads', '1', '-pix_fmt', 'gray',
                                '-fps_mode', 'passthrough', '-f', 'rawvideo', 'pipe:1'],
                          env=ENV, stdout=sp.PIPE) as proc:
                timer = threading.Timer(18, proc.kill)
                timer.start()
                try:
                    first = proc.stdout.read(64 * 36)
                    decoded = monotonic()
                    rest = proc.stdout.read()
                    code = proc.wait()
                finally:
                    timer.cancel()
            frames = (len(first) + len(rest)) / (64 * 36)
            print('exit', code, 'frames', frames, 'served', served)
            assert code == 0 and len(first) == 64 * 36 and frames == FPS * SECONDS
            assert drop and retry and decoded < drop < retry and 'high5.ts' in served
            print('first decoded frame ms', round((decoded-before)*1000),
                  'disconnect ms', round((drop-before)*1000),
                  'request retry delta ms', round((retry-drop)*1000, 2))
        finally:
            httpd.shutdown()
            worker.join()


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as tmp:
        check(Path(tmp))

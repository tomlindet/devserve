import type { Plugin } from 'vite'

// Prints the devserve address with Vite's own when the dev server starts:
//
//   ➜  Local:   http://localhost:5173/
//   ➜  Tailnet: https://<machine>.<tailnet>.ts.net:5173/
//
// DEVSERVE_HOST comes from shell/devserve.sh; without it nothing changes, so
// the plugin is safe to commit in a project others run. Copy it into the
// project (or inline it in vite.config) and add `tailnetUrl()` to `plugins`.
export function tailnetUrl(): Plugin {
  return {
    apply: 'serve',
    configureServer(server) {
      const host = process.env.DEVSERVE_HOST
      if (!host) return
      const printUrls = server.printUrls.bind(server)
      server.printUrls = () => {
        printUrls()
        const local = server.resolvedUrls?.local[0]
        if (!local) return
        // The port Vite actually took (it moves on when 5173 is busy).
        const url = `https://${host}:${new URL(local).port}/`
        server.config.logger.info(
          `  \x1b[32m➜\x1b[39m  \x1b[1mTailnet\x1b[22m: \x1b[36m${url}\x1b[39m`
        )
      }
    },
    name: 'tailnet-url'
  }
}

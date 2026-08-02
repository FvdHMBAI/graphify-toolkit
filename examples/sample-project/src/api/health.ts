export function healthCheck(): { status: string; uptime: number } {
  return {
    status: 'ok',
    uptime: process.uptime(),
  }
}

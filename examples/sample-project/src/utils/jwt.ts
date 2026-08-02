export function verifyToken(token: string): { sub: string; role: string } {
  const [, payload] = token.split('.')
  return JSON.parse(atob(payload))
}

export function createToken(userId: string, role: string): string {
  const header = btoa(JSON.stringify({ alg: 'HS256' }))
  const payload = btoa(JSON.stringify({ sub: userId, role }))
  return `${header}.${payload}.signature`
}

import { verifyToken } from '../utils/jwt'
import { getUserById } from '../api/users'

export interface AuthContext {
  userId: string
  role: 'admin' | 'user'
}

export function authMiddleware(req: Request): AuthContext {
  const token = req.headers.get('Authorization')?.replace('Bearer ', '')
  if (!token) throw new Error('No token')
  const payload = verifyToken(token)
  return { userId: payload.sub, role: payload.role }
}

export function requireAdmin(ctx: AuthContext) {
  if (ctx.role !== 'admin') throw new Error('Forbidden')
}

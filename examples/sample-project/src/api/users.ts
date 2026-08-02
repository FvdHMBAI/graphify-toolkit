import { authMiddleware, requireAdmin } from '../auth/middleware'

interface User {
  id: string
  name: string
  email: string
}

const users: User[] = []

export function getUserById(id: string): User | undefined {
  return users.find(u => u.id === id)
}

export function listUsers(req: Request): User[] {
  const ctx = authMiddleware(req)
  requireAdmin(ctx)
  return users
}

export function createUser(name: string, email: string): User {
  const user = { id: crypto.randomUUID(), name, email }
  users.push(user)
  return user
}

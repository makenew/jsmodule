import assert from 'node:assert/strict'
import { test } from 'node:test'

import { todo } from './todo.js'

test('todo: returns argument', () => {
  assert.equal(todo('todo'), 'todo', 'returns input')
})

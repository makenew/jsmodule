import test from 'ava'

import { todo } from '@makenew/jsmodule'

test('todo: returns argument', (t) => {
  t.is(todo('todo'), 'todo', 'returns input')
})

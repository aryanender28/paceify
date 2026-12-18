import Task, { PRIORITIES, STATUSES } from '../models/Task.js';
import { HttpError } from '../utils/httpError.js';
import { escapeRegex, parseIsoDate, pick } from '../utils/validation.js';

const EDITABLE_FIELDS = ['title', 'description', 'priority', 'dueDate', 'dueTime', 'estimatedMinutes', 'category', 'status'];
const LIST_STATUSES = [...STATUSES, 'overdue', 'upcoming'];

function taskInput(body) {
  const data = pick(body, EDITABLE_FIELDS);
  if (data.dueDate != null) data.dueDate = parseIsoDate(data.dueDate, 'dueDate');
  if (data.dueTime === '') data.dueTime = null;
  return data;
}

// Every lookup is scoped by the authenticated user: another user's task is indistinguishable from a missing one.
async function findOwnedTask(req) {
  const task = await Task.findOne({ _id: req.params.id, user: req.user._id });
  if (!task) throw new HttpError(404, 'Task not found');
  return task;
}

function queryString(value, field) {
  if (value !== undefined && typeof value !== 'string') throw new HttpError(400, `${field} must be a single value`);
  return value?.trim() || undefined;
}

export async function listTasks(req, res) {
  const status = queryString(req.query.status, 'status');
  const priority = queryString(req.query.priority, 'priority');
  const category = queryString(req.query.category, 'category');
  const search = queryString(req.query.q, 'q');
  const from = queryString(req.query.from, 'from');
  const to = queryString(req.query.to, 'to');

  const filter = { user: req.user._id };
  const due = {};
  const now = new Date();

  if (status) {
    if (!LIST_STATUSES.includes(status)) throw new HttpError(400, `status must be one of: ${LIST_STATUSES.join(', ')}`);
    // Overdue and upcoming are derived: pending tasks whose due moment is before / after now.
    filter.status = STATUSES.includes(status) ? status : 'pending';
    if (status === 'overdue') due.$lt = now;
    if (status === 'upcoming') due.$gt = now;
  }
  if (priority) {
    if (!PRIORITIES.includes(priority)) throw new HttpError(400, `priority must be one of: ${PRIORITIES.join(', ')}`);
    filter.priority = priority;
  }
  if (category) filter.category = new RegExp(`^${escapeRegex(category)}$`, 'i');
  // $gte/$lte never collide with the $lt/$gt set by overdue/upcoming, so both conditions apply.
  if (from) due.$gte = parseIsoDate(from, 'from');
  if (to) due.$lte = parseIsoDate(to, 'to');
  if (Object.keys(due).length) filter.dueDate = due;
  if (search) {
    const re = new RegExp(escapeRegex(search), 'i');
    filter.$or = [{ title: re }, { description: re }, { category: re }];
  }

  const tasks = await Task.find(filter).sort({ dueDate: 1, createdAt: -1 });
  res.json({ success: true, count: tasks.length, data: tasks });
}

export async function createTask(req, res) {
  const task = await Task.create({ ...taskInput(req.body), user: req.user._id });
  res.status(201).json({ success: true, data: task });
}

export async function getTask(req, res) {
  res.json({ success: true, data: await findOwnedTask(req) });
}

export async function updateTask(req, res) {
  const task = await findOwnedTask(req);
  task.set(taskInput(req.body));
  await task.save();
  res.json({ success: true, data: task });
}

// Body { "completed": true } completes (default), { "completed": false } reopens.
export async function setTaskCompletion(req, res) {
  const completed = req.body.completed ?? true;
  if (typeof completed !== 'boolean') throw new HttpError(400, 'completed must be true or false');

  const task = await findOwnedTask(req);
  task.status = completed ? 'completed' : 'pending';
  await task.save();
  res.json({ success: true, data: task });
}

export async function deleteTask(req, res) {
  const task = await Task.findOneAndDelete({ _id: req.params.id, user: req.user._id });
  if (!task) throw new HttpError(404, 'Task not found');
  res.json({ success: true, message: 'Task deleted', data: { id: task.id } });
}

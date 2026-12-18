import mongoose from 'mongoose';

export const PRIORITIES = ['low', 'medium', 'high'];
export const STATUSES = ['pending', 'completed'];

const taskSchema = new mongoose.Schema(
  {
    user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, immutable: true },
    title: { type: String, required: [true, 'Title is required'], trim: true, maxlength: 200 },
    description: { type: String, trim: true, maxlength: 2000, default: '' },
    priority: { type: String, enum: { values: PRIORITIES, message: 'Priority must be low, medium or high' }, default: 'medium' },
    // The due moment as a UTC instant. Clients send ISO 8601 with a timezone.
    dueDate: { type: Date, default: null },
    // Wall-clock time the user picked ("HH:mm", 24h), kept for display; null means "any time that day".
    dueTime: { type: String, match: [/^([01]\d|2[0-3]):[0-5]\d$/, 'Due time must be HH:mm (24h)'], default: null },
    estimatedMinutes: {
      type: Number,
      min: [0, 'Estimated duration cannot be negative'],
      max: [1440, 'Estimated duration cannot exceed 1440 minutes'],
      validate: { validator: Number.isInteger, message: 'Estimated duration must be a whole number of minutes' },
      default: 30,
    },
    category: { type: String, trim: true, maxlength: 50, default: 'General' },
    status: { type: String, enum: { values: STATUSES, message: 'Status must be pending or completed' }, default: 'pending' },
    completedAt: { type: Date, default: null },
  },
  {
    timestamps: true,
    toJSON: {
      transform(_doc, ret) {
        ret.id = ret._id;
        delete ret._id;
        delete ret.__v;
        return ret;
      },
    },
  },
);

taskSchema.index({ user: 1, dueDate: 1 });
taskSchema.index({ user: 1, status: 1 });

taskSchema.pre('save', function () {
  if (this.isModified('status')) this.completedAt = this.status === 'completed' ? new Date() : null;
});

export default mongoose.model('Task', taskSchema);

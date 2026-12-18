import mongoose from 'mongoose';
import bcrypt from 'bcrypt';
import { EMAIL_PATTERN } from '../utils/validation.js';

const SALT_ROUNDS = 12;

const userSchema = new mongoose.Schema(
  {
    name: { type: String, required: [true, 'Name is required'], trim: true, maxlength: 80 },
    email: {
      type: String,
      required: [true, 'Email is required'],
      unique: true,
      lowercase: true,
      trim: true,
      maxlength: 254,
      match: [EMAIL_PATTERN, 'Email is invalid'],
    },
    // bcrypt only uses the first 72 bytes, so longer passwords are rejected rather than silently truncated.
    password: {
      type: String,
      required: [true, 'Password is required'],
      minlength: [8, 'Password must be at least 8 characters'],
      maxlength: [72, 'Password must be at most 72 characters'],
      select: false,
    },
    // Minutes of focused work the user can realistically do per day: Paceify's daily capacity.
    dailyCapacityMinutes: { type: Number, default: 480, min: 0, max: 1440 },
    // Embedded in every JWT; bumping it revokes all tokens issued before.
    tokenVersion: { type: Number, default: 0, select: false },
    // Password reset: only a keyed hash of the emailed code is kept, with its expiry and guess count.
    resetCodeHash: { type: String, select: false },
    resetCodeExpires: { type: Date, select: false },
    resetCodeAttempts: { type: Number, select: false },
  },
  {
    timestamps: true,
    toJSON: {
      transform(_doc, ret) {
        ret.id = ret._id;
        delete ret._id;
        delete ret.__v;
        delete ret.password;
        delete ret.tokenVersion;
        delete ret.resetCodeHash;
        delete ret.resetCodeExpires;
        delete ret.resetCodeAttempts;
        return ret;
      },
    },
  },
);

// Mongoose validates before pre('save'), so length rules apply to the plain password.
userSchema.pre('save', async function () {
  if (!this.isModified('password')) return;
  this.password = await bcrypt.hash(this.password, SALT_ROUNDS);
  if (!this.isNew) this.tokenVersion += 1;
  // Any password change (reset or from the profile) also kills an outstanding reset code.
  this.resetCodeHash = undefined;
  this.resetCodeExpires = undefined;
  this.resetCodeAttempts = undefined;
});

userSchema.methods.comparePassword = function (plain) {
  return bcrypt.compare(plain, this.password);
};

export default mongoose.model('User', userSchema);

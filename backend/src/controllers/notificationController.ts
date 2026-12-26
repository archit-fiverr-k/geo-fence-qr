import { Request, Response } from 'express';
import { z } from 'zod';
import { query } from '../config/db';
import { parse } from '../utils/http';

export const getNotifications = async (req: Request, res: Response): Promise<void> => {
  const result = await query(
    `SELECT id, lecture_id, type, title, message, is_read, created_at
       FROM notifications WHERE user_id = $1
      ORDER BY created_at DESC LIMIT 50`,
    [req.user!.id],
  );
  res.json({ success: true, unreadCount: result.rows.filter((n) => !n.is_read).length, data: result.rows });
};

export const markRead = async (req: Request, res: Response): Promise<void> => {
  const id = parse(z.guid(), req.params.id);
  await query(`UPDATE notifications SET is_read = true WHERE id = $1 AND user_id = $2`, [id, req.user!.id]);
  res.json({ success: true });
};

export const markAllRead = async (req: Request, res: Response): Promise<void> => {
  await query(`UPDATE notifications SET is_read = true WHERE user_id = $1`, [req.user!.id]);
  res.json({ success: true });
};

import { Request, Response } from 'express';
import { query } from '../config/db';

export const getNotifications = async (req: Request, res: Response): Promise<void> => {
  try {
    const userId = req.user?.id;

    const notifRes = await query(
      `SELECT id, lecture_id, type, title, message, is_read, created_at
       FROM notifications
       WHERE user_id = $1
       ORDER BY created_at DESC
       LIMIT 50`,
      [userId]
    );

    const unreadCount = notifRes.rows.filter((n) => !n.is_read).length;

    res.json({
      success: true,
      unreadCount,
      data: notifRes.rows,
    });
  } catch (error: any) {
    console.error('getNotifications error:', error);
    res.status(500).json({ success: false, message: 'Internal server error' });
  }
};

export const markRead = async (req: Request, res: Response): Promise<void> => {
  try {
    const userId = req.user?.id;
    const notifId = req.params.id;

    await query(
      `UPDATE notifications SET is_read = true WHERE id = $1 AND user_id = $2`,
      [notifId, userId]
    );

    res.json({ success: true, message: 'Notification marked as read' });
  } catch (error: any) {
    console.error('markRead error:', error);
    res.status(500).json({ success: false, message: 'Internal server error' });
  }
};

export const markAllRead = async (req: Request, res: Response): Promise<void> => {
  try {
    const userId = req.user?.id;

    await query(
      `UPDATE notifications SET is_read = true WHERE user_id = $1`,
      [userId]
    );

    res.json({ success: true, message: 'All notifications marked as read' });
  } catch (error: any) {
    console.error('markAllRead error:', error);
    res.status(500).json({ success: false, message: 'Internal server error' });
  }
};

export type UserStatus = 'AVAILABLE' | 'AWAY' | 'DND';
export type PresenceState = 'ONLINE' | 'OFFLINE';
export type WorkspaceRole = 'ADMIN' | 'MEMBER';
export type ConversationType = 'DIRECT' | 'GROUP_DM';

export interface UserDTO {
  id: string;
  email: string;
  username: string;
  displayName: string;
  avatarUrl: string | null;
  status: UserStatus;
  lastSeenAt: string | null;
}

export interface WorkspaceDTO {
  id: string;
  name: string;
  slug: string;
  role: WorkspaceRole;
}

export interface ConversationDTO {
  id: string;
  workspaceId: string;
  type: ConversationType;
  name: string | null;
  lastMessageAt: string | null;
  unreadCount: number;
}

export interface MessageDTO {
  id: string;
  conversationId: string;
  authorId: string;
  parentMessageId: string | null;
  clientMessageId: string;
  content: string;
  editedAt: string | null;
  deletedAt: string | null;
  createdAt: string;
}

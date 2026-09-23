
export enum Role {
  USER = 'user',
  ASSISTANT = 'assistant',
  SYSTEM = 'system'
}

export enum MessageStatus {
  PENDING = 'pending',
  STREAMING = 'streaming',
  COMPLETE = 'complete',
  ERROR = 'error'
}

@Observed
export class ChatMessage {
  id: string;
  role: Role;
  content: string;
  status: MessageStatus;
  timestamp: number;

  constructor(role: Role, content: string, status: MessageStatus = MessageStatus.COMPLETE) {
    this.id = Date.now().toString() + Math.random().toString(36).substr(2, 9);
    this.role = role;
    this.content = content;
    this.status = status;
    this.timestamp = Date.now();
  }
}

export interface IApiMessage {
  role: string;
  content: string;
}

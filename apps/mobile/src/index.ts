import type { UserDTO } from '@luna/shared';

export const MOBILE_SHELL_READY = true;
export type MobileUserRef = Pick<UserDTO, 'id' | 'username'>;

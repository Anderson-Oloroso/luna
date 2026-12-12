import type { WorkspaceDTO } from '@luna/shared';

export const DESKTOP_SHELL_READY = true;
export type DesktopWorkspaceRef = Pick<WorkspaceDTO, 'id' | 'slug'>;

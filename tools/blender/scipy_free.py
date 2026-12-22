"""Slerp between stacks of rotation matrices, with numpy only (Blender ships no scipy)."""
import numpy as np


def slerp(a, b, t):
    d = np.einsum("nji,njk->nik", a, b)
    ang = np.arccos(((np.trace(d, axis1=1, axis2=2) - 1) / 2).clip(-1, 1))
    ax = np.stack([d[:, 2, 1] - d[:, 1, 2], d[:, 0, 2] - d[:, 2, 0], d[:, 1, 0] - d[:, 0, 1]], 1)
    n = np.linalg.norm(ax, axis=1)
    bad = (n < 1e-6) & (ang > 1)
    ax = np.where(n[:, None] > 1e-6, ax / np.maximum(n, 1e-9)[:, None], np.array([1., 0, 0]))
    if bad.any():  # half turns: any axis from the symmetric part will do
        s = (d + np.transpose(d, (0, 2, 1))) / 2 + np.eye(3)
        ax[bad] = s[bad][:, :, 0] / np.linalg.norm(s[bad][:, :, 0], axis=1, keepdims=True).clip(1e-6)
    w = ang * t
    c, s_ = np.cos(w), np.sin(w)
    K = np.zeros_like(a)
    K[:, 0, 1], K[:, 0, 2], K[:, 1, 0], K[:, 1, 2], K[:, 2, 0], K[:, 2, 1] = -ax[:, 2], ax[:, 1], ax[:, 2], -ax[:, 0], -ax[:, 1], ax[:, 0]
    R = np.eye(3) + s_[:, None, None] * K + (1 - c)[:, None, None] * (K @ K)
    return a @ R

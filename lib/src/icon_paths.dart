// Icons from the MPaint Studio design (24 grid, 1.8 stroke, round caps).
// Generated from design/canvas-generator.py.

const studioIconPaths = <String, String>{
  'back': '<path d="M15 5l-7 7 7 7"/>',
  'undo': '<path d="M9 14L4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/>',
  'redo': '<path d="M15 14l5-5-5-5"/><path d="M20 9H10a6 6 0 0 0 0 12h3"/>',
  'layers': '<path d="M12 3l9 5-9 5-9-5 9-5z"/><path d="M3 13l9 5 9-5"/>',
  'more':
      '<circle cx="5" cy="12" r="1.4" fill="currentColor"/><circle cx="12" cy="12" r="1.4" fill="currentColor"/><circle cx="19" cy="12" r="1.4" fill="currentColor"/>',
  'pencil': '<path d="M4 20l1.5-5L15 5.5a2.1 2.1 0 0 1 3 3L8.5 18 4 20z"/><path d="M13.5 7l3 3"/>',
  'ink': '<path d="M12 21v-6"/><path d="M6 10l6-7 6 7-3 5H9l-3-5z"/><circle cx="12" cy="10" r="1.2"/>',
  'airbrush':
      '<circle cx="12" cy="12" r="2"/><circle cx="12" cy="12" r="5.5" stroke-dasharray="1.5 2.5"/><circle cx="12" cy="12" r="9" stroke-dasharray="1 4"/>',
  'charcoal': '<path d="M6.5 20.5l-3-2L14 4l3 2z"/><path d="M14 4l3 2 1.5-1.2-3-2.3z"/><path d="M3 21h4"/>',
  'smudge':
      '<path d="M9 11V5.5a1.5 1.5 0 0 1 3 0V10"/><path d="M12 9.5a1.5 1.5 0 0 1 3 0V11"/><path d="M15 10.5a1.5 1.5 0 0 1 3 0V15a6 6 0 0 1-6 6h-1a6 6 0 0 1-5.2-3L4 14.5a1.5 1.5 0 0 1 2.5-1.6L9 15"/>',
  'eraser':
      '<path d="M8 20h12"/><path d="M4.5 15.5l9-9a2 2 0 0 1 2.8 0l2.2 2.2a2 2 0 0 1 0 2.8L11 19H8.5z"/><path d="M9 11l5 5"/>',
  'fill':
      '<path d="M4.5 11.5L11 5l7 7-6.5 6.5a2 2 0 0 1-2.8 0L4.5 14.3a2 2 0 0 1 0-2.8z"/><path d="M4 12.5h14"/><path d="M8.5 3.5L11 6"/><path d="M21 17c0 1.4-.9 2.5-2 2.5s-2-1.1-2-2.5 2-4 2-4 2 2.6 2 4z"/>',
  'lasso':
      '<path d="M7.5 16.2C4.8 15 3 12.8 3 10.5 3 6.4 7 3.5 12 3.5s9 2.9 9 7-4 7-9 7c-.9 0-1.8-.1-2.6-.3"/><circle cx="7" cy="17.5" r="1.8"/><path d="M7 19.3V22"/>',
  'move': '<path d="M12 3v18M3 12h18"/><path d="M9 6l3-3 3 3M9 18l3 3 3-3M6 9l-3 3 3 3M18 9l3 3-3 3"/>',
  'dropper':
      '<path d="M16.5 3.5a2.1 2.1 0 0 1 3 3L17 9l-2-2z"/><path d="M13.5 5.5l5 5"/><path d="M15 8L6 17l-1 3 3-1 9-9"/>',
  'plus': '<path d="M12 5v14M5 12h14"/>',
  'close': '<path d="M6 6l12 12M18 6L6 18"/>',
  'eye': '<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
  'eyeoff':
      '<path d="M3 3l18 18"/><path d="M10.6 5.1A10 10 0 0 1 12 5c6.5 0 10 7 10 7a17 17 0 0 1-3 3.9M6.6 6.6C3.7 8.4 2 12 2 12s3.5 7 10 7c1.7 0 3.2-.5 4.5-1.2"/><path d="M9.9 9.9a3 3 0 0 0 4.2 4.2"/>',
  'trash': '<path d="M4 7h16M10 11v6M14 11v6"/><path d="M6 7l1 13h10l1-13"/><path d="M9 7V4h6v3"/>',
  'gear':
      '<circle cx="12" cy="12" r="3"/><path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2.1 2.1M16.6 16.6l2.1 2.1M5.3 18.7l2.1-2.1M16.6 7.4l2.1-2.1"/>',
  'share': '<path d="M12 3v12"/><path d="M8 7l4-4 4 4"/><path d="M5 12v7a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-7"/>',
  'sliders': '<path d="M4 7h10M18 7h2M4 17h4M12 17h8"/><circle cx="16" cy="7" r="2"/><circle cx="10" cy="17" r="2"/>',
  'check': '<path d="M5 12l5 5 9-10"/>',
  'up': '<path d="M12 19V5M6 11l6-6 6 6"/>',
  'down': '<path d="M12 5v14M6 13l6 6 6-6"/>',
  'rename': '<path d="M4 20h4L19 9a2.8 2.8 0 0 0-4-4L4 16v4z"/>',
  'invert': '<circle cx="12" cy="12" r="8"/><path d="M12 4a8 8 0 0 1 0 16z" fill="currentColor"/>',
  'selnew': '<rect x="4" y="4" width="16" height="16" rx="3" stroke-dasharray="3 2.4"/>',
  'seladd': '<rect x="4" y="4" width="16" height="16" rx="3" stroke-dasharray="3 2.4"/><path d="M12 8.5v7M8.5 12h7"/>',
  'selsub': '<rect x="4" y="4" width="16" height="16" rx="3" stroke-dasharray="3 2.4"/><path d="M8.5 12h7"/>',
  'deselect':
      '<rect x="4" y="4" width="16" height="16" rx="3" stroke-dasharray="3 2.4"/><path d="M9 9l6 6M15 9l-6 6"/>',
  'reset': '<path d="M4 12a8 8 0 1 0 2.3-5.7"/><path d="M4 4v4h4"/>',
  'grid':
      '<rect x="4" y="4" width="7" height="7" rx="1.5"/><rect x="13" y="4" width="7" height="7" rx="1.5"/><rect x="4" y="13" width="7" height="7" rx="1.5"/><rect x="13" y="13" width="7" height="7" rx="1.5"/>',
  'grip':
      '<circle cx="9" cy="7" r="1" fill="currentColor"/><circle cx="15" cy="7" r="1" fill="currentColor"/><circle cx="9" cy="12" r="1" fill="currentColor"/><circle cx="15" cy="12" r="1" fill="currentColor"/><circle cx="9" cy="17" r="1" fill="currentColor"/><circle cx="15" cy="17" r="1" fill="currentColor"/>',
  'unlock': '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 7.5-2"/>',
  'navigator': '<rect x="3" y="5" width="18" height="14" rx="2"/><rect x="11" y="9" width="6" height="5" rx="1"/>',
  'solo':
      '<circle cx="12" cy="12" r="3"/><path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z"/><path d="M4 20 20 4"/>',
  'clone': '<path d="M9 13V8.5a3 3 0 1 1 6 0V13"/><path d="M5 13h14v4H5z"/><path d="M7 20h10"/>',
  'target': '<circle cx="12" cy="12" r="7"/><path d="M12 2v5M12 17v5M2 12h5M17 12h5"/>',
  'tile':
      '<rect x="3" y="3" width="8" height="8" rx="1"/><rect x="13" y="3" width="8" height="8" rx="1"/><rect x="3" y="13" width="8" height="8" rx="1"/><rect x="13" y="13" width="8" height="8" rx="1"/>',
  'zoomin': '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4M8 11h6M11 8v6"/>',
  'zoomout': '<circle cx="11" cy="11" r="7"/><path d="M20 20l-4-4M8 11h6"/>',
  'turnleft': '<path d="M4 12a8 8 0 1 0 2.3-5.7"/><path d="M4 3v4h4"/>',
  'turnright': '<path d="M20 12a8 8 0 1 1-2.3-5.7"/><path d="M20 3v4h-4"/>',
  'fit': '<path d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5"/>',
  'comps':
      '<rect x="4" y="4" width="11" height="11" rx="2"/><path d="M9 20h9a2 2 0 0 0 2-2V9"/><path d="M8 8l3 3 4-5"/>',
  'comic': '<rect x="3" y="3" width="18" height="18" rx="1"/><path d="M3 11h18M12 11v10"/><path d="M7 6.5h6"/>',
  'selectall': '<rect x="4" y="4" width="16" height="16" rx="2" stroke-dasharray="3 2"/><path d="M8 15c2-5 5 1 8-5"/>',
  'pad':
      '<rect x="7" y="3" width="10" height="18" rx="2"/><path d="M10 9l2.5 2.5L10 14"/><path d="M3.5 9c1.4 1.6 1.4 4.4 0 6M20.5 9c-1.4 1.6-1.4 4.4 0 6"/>',
  'cube': '<path d="M12 3l8 4.5v9L12 21l-8-4.5v-9L12 3z"/><path d="M4 7.5l8 4.5 8-4.5M12 12v9"/>',
  'sun':
      '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2.5M12 19v2.5M2.5 12H5M19 12h2.5M5.3 5.3l1.8 1.8M16.9 16.9l1.8 1.8M5.3 18.7l1.8-1.8M16.9 7.1l1.8-1.8"/>',
  'vector':
      '<path d="M4 18c4-10 8 4 16-10"/><rect x="2.5" y="16.5" width="3" height="3"/><rect x="18.5" y="6.5" width="3" height="3"/><circle cx="11" cy="12" r="1.5"/>',
  'flatten': '<path d="M4 16h16M4 20h16"/><path d="M7 12c3-6 6 2 10-6"/>',
  'bend': '<path d="M4 18c3-12 13-12 16 0"/><circle cx="12" cy="9" r="2"/>',
  'thicker': '<path d="M5 19L19 5" stroke-width="4"/>',
  'thinner': '<path d="M5 19L19 5" stroke-width="1"/>',
  'smooth': '<path d="M3 15c3-4 5 2 8-2s5-4 10 0"/>',
  'front': '<rect x="9" y="9" width="11" height="11" rx="2"/><path d="M4 15V6a2 2 0 0 1 2-2h9"/>',
  'toback': '<rect x="4" y="4" width="11" height="11" rx="2"/><path d="M20 9v9a2 2 0 0 1-2 2H9"/>',
  'lines': '<path d="M4 6h16M4 10h16" stroke-dasharray="2 2"/><path d="M4 14h16"/><path d="M4 18h16"/>',
  'history': '<path d="M3 12a9 9 0 1 0 3-6.7L3 8"/><path d="M3 3v5h5"/><path d="M12 7v5l3 2"/>',
  'print': '<path d="M7 9V3h10v6"/><rect x="3" y="9" width="18" height="8" rx="2"/><path d="M7 14h10v7H7z"/>',
  'minus': '<path d="M5 12h14"/>',
  'tween':
      '<rect x="2" y="8" width="6" height="8" rx="1"/><rect x="16" y="8" width="6" height="8" rx="1"/><path d="M10 12h1M13 12h1" stroke-dasharray="1 1"/>',
  'pose': '<circle cx="12" cy="4.5" r="2"/><path d="M12 7v7M6 9l6 1 6-3M12 14l-4 7M12 14l4 7"/>',
  'lock': '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
  'flip': '<path d="M12 3v18"/><path d="M9 7L4 17h5zM15 7l5 10h-5z"/>',
  'duplicate':
      '<rect x="8" y="8" width="12" height="12" rx="2"/><path d="M16 8V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v8a2 2 0 0 0 2 2h2"/>',
  'hand':
      '<path d="M8 12V6a1.5 1.5 0 0 1 3 0v5M11 10V4.5a1.5 1.5 0 0 1 3 0V10M14 10V5.5a1.5 1.5 0 0 1 3 0V13a7 7 0 0 1-7 7h-.5a6 6 0 0 1-4.8-2.4L3 14.5a1.5 1.5 0 0 1 2.4-1.8L8 15"/>',
  'pen': '<path d="M4 20l1.5-5L15 5.5a2.1 2.1 0 0 1 3 3L8.5 18 4 20z"/>',
  'play': '<path d="M8 5.5v13l11-6.5-11-6.5z"/>',
  'pause': '<path d="M8.5 5v14"/><path d="M15.5 5v14"/>',
  'film':
      '<rect x="3.5" y="5" width="17" height="14" rx="2"/><path d="M7.5 5v14"/><path d="M16.5 5v14"/><path d="M3.5 9.5h4"/><path d="M3.5 14.5h4"/><path d="M16.5 9.5h4"/><path d="M16.5 14.5h4"/>',
  'search': '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>',
  'wand':
      '<path d="M4 20L14.5 9.5"/><path d="M13 8l3 3"/><path d="M17 3v3"/><path d="M20.5 6.5l-2 2"/><path d="M21 11h-3"/><path d="M12 4.5l2 2"/>',
  'gradient':
      '<rect x="4" y="4" width="16" height="16" rx="3"/><path d="M9 4v16" stroke-dasharray="1.5 2"/><path d="M14 4v16" stroke-dasharray="1 3.5"/>',
  'radial':
      '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="4.5" stroke-dasharray="1.5 2"/><circle cx="12" cy="12" r="1.2" fill="currentColor"/>',
  'feather': '<path d="M20 4C12 4 7 9 7 17v3"/><path d="M7 16c5 0 9-3 11-8"/><path d="M10 12h5"/>',
  'copy':
      '<rect x="8" y="8" width="12" height="12" rx="2"/><path d="M16 8V6a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v8a2 2 0 0 0 2 2h2"/>',
  'frames':
      '<rect x="3.5" y="6" width="5" height="12" rx="1"/><rect x="9.5" y="6" width="5" height="12" rx="1"/><rect x="15.5" y="6" width="5" height="12" rx="1"/>',
  'liquify': '<path d="M3 15c3-1 4-5 7-5s3 4 6 4 4-3 5-4"/><path d="M14 6l3 3-3 3"/><path d="M6 19h12"/>',
  'twirl': '<path d="M12 12a2 2 0 1 0 2 2 4 4 0 1 0-4-4 6 6 0 1 0 6 6"/><path d="M19 13l-1 4-4-1"/>',
  'twirlLeft': '<path d="M12 12a2 2 0 1 1-2 2 4 4 0 1 1 4-4 6 6 0 1 1-6 6"/><path d="M5 13l1 4 4-1"/>',
  'pinch': '<path d="M4 4l5 5M20 4l-5 5M4 20l5-5M20 20l-5-5"/><path d="M9 6v3H6M15 6v3h3M9 18v-3H6M15 18v-3h3"/>',
  'expand': '<path d="M9 9L4 4M15 9l5-5M9 15l-5 5M15 15l5 5"/><path d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5"/>',
  'restore': '<path d="M4 12a8 8 0 1 0 2.5-5.8"/><path d="M4 4v4h4"/>',
  'ruler':
      '<rect x="2.5" y="8" width="19" height="8" rx="1.5" transform="rotate(-20 12 12)"/><path d="M7.5 10.6l.7 1.9M11 9.3l1 2.8M14.5 8l.7 1.9"/>',
  'reference':
      '<rect x="3" y="4" width="18" height="14" rx="2"/><path d="M3 15l5-5 4 4 3-3 6 6"/><circle cx="15.5" cy="8.5" r="1.5"/>',
  'folder': '<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>',
  'chevronRight': '<path d="M9 6l6 6-6 6"/>',
  'chevronDown': '<path d="M6 9l6 6 6-6"/>',
  'mask': '<rect x="4" y="4" width="16" height="16" rx="3"/><circle cx="12" cy="12" r="4.5"/>',
  'ungroup': '<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><path d="M9 13h6"/>',
  'text': '<path d="M5 7V4.5h14V7"/><path d="M12 4.5v15"/><path d="M9 19.5h6"/>',
  'image':
      '<rect x="3.5" y="5" width="17" height="14" rx="2"/><circle cx="9" cy="10" r="1.6"/><path d="M20.5 16l-5-5-8 8"/>',
  'adjust': '<path d="M12 3s6 6.5 6 11a6 6 0 0 1-12 0c0-4.5 6-11 6-11z"/><path d="M12 8v12"/>',
};

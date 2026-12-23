// Stroke previews for the brush list, from the MPaint Studio design.

const presetPreviews = <String, String>{
  'pencil':
      '<path d="M6 24 C30 8 50 30 72 18 S114 8 134 16" fill="none" stroke="#55555C" stroke-width="2.2" stroke-linecap="round" stroke-dasharray="2 0.8" opacity="0.85"/>',
  'ink':
      '<path d="M6 25 C30 10 50 30 72 18 S114 9 134 15 L134 17 C114 12 96 22 72 21 S30 15 6 26 Z" fill="#1D1D21" stroke="#1D1D21" stroke-width="1.2" stroke-linejoin="round"/>',
  'airbrush':
      '<g fill="none" stroke="#1E6FD9" stroke-linecap="round"><path d="M10 20 C40 8 80 30 130 16" stroke-width="22" opacity="0.10"/><path d="M10 20 C40 8 80 30 130 16" stroke-width="14" opacity="0.14"/><path d="M10 20 C40 8 80 30 130 16" stroke-width="6" opacity="0.22"/></g>',
  'charcoal':
      '<path d="M8 22 C34 10 56 28 76 18 S116 10 132 16" fill="none" stroke="#2B2B30" stroke-width="9" stroke-linecap="round" stroke-dasharray="3 1.2 1 1.6" opacity="0.8"/>',
};

const presetDescriptions = <String, String>{
  'pencil': 'Soft graphite with paper grain',
  'ink': 'Crisp lines that taper with pressure',
  'airbrush': 'Soft, even spray for shading',
  'charcoal': 'Rough, grainy and dark',
};

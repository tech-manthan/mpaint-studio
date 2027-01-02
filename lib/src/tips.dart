/// A short tip shown the first time each tool or panel is used, keyed by
/// the tool's or panel's name.
const Map<String, String> firstUseTips = {
  'smudge': 'Drag over paint to blend it. The brush you pick sets the smudge tip.',
  'eraser': 'The eraser uses the tip of the brush you pick, so a soft brush erases softly.',
  'fill': 'Tap an area to fill it. Choose a gradient in the bar at the top to drag one instead.',
  'select': 'Draw around a part to select it. Painting and filters then stay inside it.',
  'move': 'Drag to move the layer, pinch or use the corners to turn and resize it, then tap Done.',
  'symmetry': 'Pick a mirror and draw on one side: the other side follows.',
  'guides': 'Turn on Snap to keep lines along the guide. Drag the round handles on the drawing to move it.',
  'adjust': 'Each change shows on the drawing when you let go of a slider. Apply keeps it, Cancel takes it away.',
  'text': 'Type, pick a font and size, then drag the text into place before you add it.',
  'layers': 'Tap a layer to paint on it. The menu on a layer has masks, groups and more.',
  'liquify': 'Drag to push the drawing. Twirl, pinch and expand work while you hold still.',
  'warp':
      'Drag the mesh points to bend the layer. Pins: tap to put a pin, drag it, and pins you leave still hold that part. Perspective: drag the four corners to lay the layer on a wall or a box.',
  'shapes':
      'Pen: tap for corners, drag for smooth curves, tap the first point to close, then Done. Box, Oval, Star and Line: drag corner to corner. They go on a stroke layer, so they stay sharp and you can change them with Edit lines.',
  'pixel': 'Brushes now paint whole pixels. Zoom in to see the grid. Size 1 is one pixel.',
  'animation': 'Each layer is one frame. The faint red and green show the frames before and after.',
  'clone': 'Tap the spot to copy from, then paint somewhere else. Pick a new spot with the target button.',
  'wrap': 'What leaves one edge comes back in at the other, so the drawing repeats without seams.',
  'comps': 'Tap a comp to show its layers again. The tick saves the layers as they are now into it.',
  'comic':
      'Draw on the Art layer under the panels. The gaps and margin stay clean, and you can move the borders like any layer.',
  'gaps':
      'Fills now close small gaps where lines don\'t quite meet, so colour stays inside. Turn it off for open areas.',
  'sound':
      'The sound plays with the frames and goes into the video. Drag along its strip to find a frame, and nudge the sound earlier or later to line up a beat.',
  'strokes':
      'Lines on a stroke layer stay editable. Pick Edit lines (A) to move, bend, recolour or delete any line. Fill and filters turn it into a plain layer.',
  'writing': 'Write on the layer above the lines. Hide the Writing lines layer before you share, or keep it.',
  'rangoli': 'Draw near the middle: every stroke repeats round it. Your palette has rangoli colours if it was empty.',
  'history': 'Slide back to see any earlier step. Drawing from there starts a new path and drops the later steps.',
  'tween': 'Move, turn or resize this end frame. The frames between are drawn for you when you tap the tick.',
  'pose': 'The figure is on its own faint layer. Draw over it on the layer above, then hide or delete it.',
  'search': 'Type part of a tool or setting name, like blur or grid, and pick it from the list.',
};

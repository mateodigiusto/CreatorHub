# Spec: Story sequencing and Carousel maker, built from the creator's own photos

Status: draft for build. Written 2 December 2026.
Applies to: the app at `creatorhub-app/public/studio/app/index.html` and the `studio` server function.

## 1. Summary

Today both screens write slides with AI and draw them as text on a coloured background. This spec changes them so every sequence is built from the creator's **own photos**. The creator uploads photos once into a library. A sequence then picks the best photo for each frame, lays the copy over it in a chosen **style**, and lets the creator adjust any single frame.

Two outputs, one engine:

| | Story sequencing | Carousel maker |
|---|---|---|
| Format | 9:16, 1080 × 1920 | 4:5, 1080 × 1350 |
| Length | 5 to 7 frames | 6 to 10 slides |
| Reading | One idea per frame, tapped through | Swiped, first slide is the hook |
| Last frame | Reply or link prompt | Save, follow or comment prompt |

"Core Source Maker" in the brief means **Carousel maker**, confirmed by Mateo.

## 2. User workflow

1. **Upload photos.** The creator opens Photo library and adds photos, by picking files or dropping them. Each photo is analysed once (section 4.2). They can add a short note or tags to any photo.
2. **Start a sequence.** In Story sequencing or Carousel maker they type what it is about, and pick what it should do (sell, teach, share a win, announce, engage).
3. **Pick a style.** A preset, or one of their saved styles, or "Create a style" (section 3).
4. **Optional: say how photos should be chosen.** One line that applies to the whole sequence, with three quick options and a free-text box (section 4.4).
5. **Generate.** The app writes the copy for each frame, chooses a photo for each frame, and draws the frames. Progress shows per stage: writing, choosing photos, drawing.
6. **Review.** All frames show in order. The creator can reorder, add or remove frames.
7. **Adjust a frame.** Click a frame to open it: edit the headline and supporting line, swap the photo, move or zoom the crop, change the layout for that frame (section 5).
8. **Finish.** Save all frames as PNG files in a zip with the caption as a text file, or save one frame. The sequence stays in "Your sequences" and can be reopened and changed.

A sequence can be made with no AI at all ("Start blank"): the creator picks photos and types the copy by hand. Styles and export work the same.

## 3. Styles

A style decides how a frame looks. It matters as much as the order of the frames, so it is a saved object, not a set of one-off choices.

### 3.1 What a style is

```
Style {
  id, name
  base            // preset it started from, or null
  fonts           { head: family + weight, body: family + weight }
  case            // "upper" | "sentence"
  colors          { text, accent, panel, panelOpacity }
  photo           { treatment: "full" | "top" | "inset" | "split",
                    overlay: "none" | "gradient" | "tint",
                    overlayStrength: 0..1, grade: "none" | "warm" | "cool" | "mono" }
  text            { position: "bottom" | "center" | "top",
                    align: "left" | "center",
                    box: "none" | "panel" | "highlight" }
  marks           { counter: bool, progress: bool, handle: bool, swipeCue: bool }
  highlight       // how the key word is marked: "accent" | "block" | "none"
  description     // free text from the creator, used when AI builds or adjusts the style
  refs            // up to 3 reference images the creator gave
}
```

Every field has a default from the base preset, so a style can be as small as a name and two changes.

### 3.2 Presets

Ship five to start, carried over from the current looks and extended with photo treatment:

| Preset | Photo | Text |
|---|---|---|
| Ink | Full bleed, dark gradient from the bottom | White bold, bottom left, blue key word |
| Paper | Inset photo on cream, soft shadow | Dark serif-weight sans, under the photo |
| Signal | Full bleed, green tint | White, centred, green key word |
| Dusk | Split: photo top, plum panel bottom | White on the panel |
| Studio | Full bleed, no overlay | White text on a black highlight block |

### 3.3 Creating a style

Three ways in, all ending in the same saved object:

- **From a preset.** Open a preset, change fonts, colours, photo treatment and text position with simple controls, save under a new name.
- **From a description.** The creator types "minimal, cream background, black serif headlines, photos small with rounded corners". The server turns that into a Style object (new skill `style_from_text`). The creator sees a live preview on one of their own photos and adjusts before saving.
- **From references.** The creator adds up to three screenshots of posts they like. The server reads them (same skill, with images) and proposes a Style. Rule: borrow the feel, never copy a logo or exact layout.

### 3.4 Applying a style

- A sequence stores `styleId` plus a **snapshot** of the style at creation. Editing a style later does not silently change old sequences. Reopening an old sequence offers "Update to the current version of this style".
- Changing the style of an open sequence redraws every frame at once. Per-frame overrides (section 5) are kept where they still make sense: copy and photo are kept, layout overrides are dropped with a notice.
- One style can be set as the default for new sequences. The creator's Brand map and saved style are sent with every generation, so copy and look stay consistent without re-entering anything.

### 3.5 Saving

Styles are saved to the creator's workspace (collection `poststyles`), synced like everything else, and listed under "Your styles" above the presets. Rename, duplicate and delete are available. Deleting a style does not change sequences already made with it.

## 4. Photo library and image selection

### 4.1 Library

- Collection `photos`. Each item: `id, name, addedAt, width, height, thumb, full, note, tags[], analysis, usedIn[]`.
- Accepts JPEG, PNG, WebP and HEIC. Videos are out of scope for v1.
- On upload the browser makes two versions: a thumbnail (about 400 px) for lists and a working copy (longest side 2160 px, JPEG) for drawing. The original file is not kept by the app.
- Storage: see open question Q1. The spec assumes the working copy is stored so sequences can be reopened on another device.

### 4.2 Analysis (once per photo)

When a photo is added, the server describes it with a vision call (new skill `photo_describe`, quick model) and returns:

```
analysis {
  caption        // one plain sentence: who, what, where
  subjects[]     // "creator", "client", "product", "laptop", "stage"...
  setting        // "office", "outdoors", "gym"...
  mood           // "calm", "energetic", "serious"...
  hasFace, faceBox, focusBox   // where the subject is, for safe cropping
  textSpace      // which areas are calm enough to carry text: top | bottom | left | right | none
  quality        // 0..1: sharpness, exposure
  orientation    // portrait | landscape | square
}
```

The creator can correct the caption or tags. Corrections win over the analysis.

### 4.3 Default selection

For each frame the system picks the **best-suited** photo. It is a score, not a rule:

```
score(photo, frame) =
    relevance      // how well the photo's caption, subjects and tags match the frame's copy and role
  + fit            // textSpace matches where the style puts text; orientation suits the format
  + quality
  - reusePenalty   // large if used earlier in this sequence, small if used in another recent sequence
  - neighbourPenalty  // similar to the photo on the frame before
```

- **Reuse.** The same photo is not used twice in a sequence, and photos used in recent sequences are pushed down. Reuse is allowed when it is necessary: the library is smaller than the sequence, or every unused photo scores far below a used one. When a photo is reused, the frame shows a small "used before" mark so the creator knows.
- **Frame roles.** The first frame (hook) favours a strong face or a striking image. Proof frames favour screenshots, results or clients. The last frame (call to action) favours the creator's face.
- **Where it runs.** Relevance is judged by the model in one call (new skill `photos_pick`): it receives the frame copy and the library as text (captions, tags, usage), not the images, and returns a ranked choice per frame with a one-line reason. Fit, quality and the penalties are applied in the app. This keeps the call cheap and the result explainable.
- **Empty or thin library.** With no photos the creator is sent to upload first. With fewer than four, generation still runs and says how many more photos would avoid repeats.

### 4.4 User-directed selection

One instruction applies to the whole sequence. Three presets plus free text:

- **Prefer variety** (default): different subjects and settings from frame to frame.
- **Keep one subject**: stay with the same person or product throughout.
- **Keep one shoot**: stay within photos that look like the same day and place.
- **Free text**: "only photos with me in them", "use the event photos", "no screenshots".

The instruction is sent to `photos_pick` and also changes the penalties: "keep one subject" turns the neighbour penalty off and removes the cross-sequence reuse penalty.

A photo can be **pinned** to a frame or **excluded** from the sequence. Pins and exclusions always win over the instruction. "Choose again" re-runs selection for unpinned frames only.

## 5. Per-frame editing

Clicking a frame opens it large, with the other frames in a strip below.

- **Copy.** Headline and supporting line are edited in place. The frame redraws as the creator types. Text shrinks to fit its box and never runs off the frame. A key word can be marked for the style's highlight.
- **Rewrite with AI.** "Shorter", "Punchier", or a typed request, for this frame only. The other frames are sent as context so the voice stays the same.
- **Photo.** "Swap photo" shows the next best choices with their reasons, then the whole library. Choosing one pins it.
- **Crop.** Drag to move the photo and pinch or scroll to zoom. The default crop keeps the face or focus area clear of the text.
- **Layout override.** Text position and photo treatment can be changed for this frame only. Marked as an override so a later style change can warn before dropping it.
- **Frame actions.** Duplicate, delete, move left or right, add a frame after this one.

Every change saves automatically. Undo covers the last 20 changes in the session.

## 6. Data model

```
Sequence {
  id, title, format: "story" | "carousel", goal, topic
  styleId, styleSnapshot
  selection { mode: "variety" | "subject" | "shoot" | "custom", text }
  frames [ {
      role: "hook" | "point" | "proof" | "cta"
      head, body, highlight
      photoId, pinned: bool, reason
      crop { x, y, zoom }
      overrides { textPosition?, treatment? }
  } ]
  caption, excludedPhotoIds[], createdAt, updatedAt
}
```

Sequences stay in the existing `queue` collection so sequences made before this change still open; they have no `photoId` and draw as text-only frames.

## 7. Generation pipeline

All AI calls go through the `studio` server function, on the owner's Claude key, counted against the creator's monthly allowance.

| Step | Skill | Model | Notes |
|---|---|---|---|
| Describe a photo | `photo_describe` (new) | quick, vision | Once per photo, on upload |
| Write the frames | `script_write` (exists) | main | Already returns hook, beats, call to action, caption |
| Choose photos | `photos_pick` (new) | quick | Text in, ranked choices out |
| Build a style | `style_from_text` (new) | main, vision when references are given | Returns a Style object |
| Rewrite one frame | `frame_rewrite` (new) | quick | |

**Drawing** stays in the browser on a canvas, as today. This keeps frames instant to edit, costs nothing per redraw, and the photos never have to be sent anywhere to be drawn.

**Compatibility with Claude-based design generation.** The Style object and the Sequence object are plain JSON, so a design model can produce or change them directly. Two extension points are kept open:

- A model may return a full Style object from a description or references (in scope for v1, section 3.3).
- A model may return a free-form layout for a single frame as HTML and CSS, rendered to an image. Out of scope for v1 (see Q4).

## 8. Limits

- Photos: 300 per creator, 25 MB per file before resizing.
- `photo_describe`: counted per photo. Uploading 100 photos is 100 quick calls; the app shows this before a large upload starts.
- Sequences per day: no separate cap; they count against the existing daily request and monthly spend limits.
- A generation makes two calls (write, pick). A typical sequence should cost a few cents. To be measured (Q6).

## 9. Assumptions

- **A1.** Confirmed, no longer an assumption: "Core Source Maker" is the Carousel maker.
- **A2.** Photos only in v1. Video frames and stock images are out of scope.
- **A3.** No blank templates: a frame with no photo is allowed only in "Start blank" or for sequences made before this change.
- **A4.** Output is image files the creator posts by hand. Auto-posting is out of scope.
- **A5.** One creator, one library. No shared team libraries.
- **A6.** Drawing happens in the browser, not on the server.

## 10. Open questions

- **Q1. Where do photos live?** The rest of the product keeps footage on the creator's computer. Photos are small, and a library that works on phone and laptop needs them stored on the server. That needs storage (the Supabase project is on the free plan, 50 MB per file, 1 GB total) and a privacy line in the app. Alternative: keep photos only in the browser on one device. Decision needed before build.
- **Q2. Faces and people.** Should the app recognise "this is the creator" across photos, so "keep one subject" is reliable? That is face matching, with privacy implications. v1 proposal: no face matching; rely on captions and a "this is me" tag the creator sets.
- **Q3. How far does "reuse only when necessary" look back?** Proposal: the last 10 sequences or 30 days, whichever is shorter.
- **Q4. Free-form AI layouts.** Do we want the model to design individual frames beyond the Style fields? It gives more variety and less consistency, and needs a renderer for HTML to image.
- **Q5. Fonts.** Custom styles are limited to fonts we can load and draw reliably. Proposal: a fixed list of about 12. Uploading a brand font is a later feature.
- **Q6. Cost.** Measure a real 7-frame sequence and a 50-photo upload before setting any separate limits.
- **Q7. Reference images for styles.** How close is too close to someone else's design? Proposal: the instruction to the model says to take colours, type feel and spacing only.
- **Q8. HEIC.** iPhone photos arrive as HEIC. Chrome cannot decode it natively. Either convert in the browser with a library or accept only what the browser can open.

## 11. Build order

1. Photo library: upload, resize, list, note and tags, delete.
2. `photo_describe` and the stored analysis.
3. Style object, the five presets with photo treatments, and the new drawing code.
4. `photos_pick`, the score, reuse tracking, pin and exclude.
5. The frame editor: copy, swap, crop, overrides.
6. Style builder: from a preset, from a description, from references.
7. Whole-sequence selection instruction and "Choose again".
8. Measure cost and time, then set limits.

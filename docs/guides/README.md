# Guides

<!-- house style -->

Press the shutter on an E-M5 III and several parts of the firmware take turns: a key interrupt, a task, the shooting
sequencer, the sensor, the image pipe and the card writer. Each guide here follows one process like that through
firmware 1.7, in the order the camera runs it, and explains what happens and why.

## Key points

- Start with Before you start and Rhapsody and OXF, which cover the pieces and the words the other guides use.
- Addresses sit in a collapsed "Where in the firmware" box under each step. The full detail is on the reference pages
  each guide links to.
- Each guide says which steps are still untraced.



## The guides

| guide | what it covers |
|---|---|
| [Before you start](before-you-start.md) | the pieces of the camera and the words the guides use, read this first |
| [Rhapsody and OXF](rhapsody-and-oxf.md) | why so much of the code looks generated |
| [Taking a photo](taking-a-photo.md) | one still photo from half-press to the file on the card |
| [Boot](boot.md) | what runs from power-on until the camera is ready |
| [Operating system](operating-system.md) | tasks, events, queues and interrupts in the real-time OS under everything |
| [MN103 primer](mn103-primer.md) | the control CPU's instruction set, enough to read the disassembly |
| [Core communication](cores.md) | locks, doorbell interrupts and cross-core calls between the MN103 cores |
| [Buttons](button-press.md) | from a key press to the app reacting |
| [Live view](live-view.md) | how a live-view frame gets from the sensor to the display |
| [Firmware files and updates](firmware-file.md) | the update file, how the camera installs it, and how to recover |
| [Frame pools and memory](frame-pools-and-memory.md) | the address space, the heap and the frame pools that hold images in memory |
| [Settings and menus](settings-and-menus.md) | how a setting gets from a menu row to the saved settings, and how new rows are added |
| [Feature ports](port-anatomy.md) | what a feature port from a newer body involved, with Live ND as the worked example |
| [Drawing to the screen](drawing-to-the-screen.md) | the GUI layers, the 2D draw engine and the vector GPU that draws Color Creator and a few other screens |
| [Drawing your own graphics](drawing-your-own.md) | boxes, curves, pictures, text, animation and touch with the firmware's own drawing calls, tried in an emulator |
| [Using the vector GPU](vector-gpu.md) | two ways to draw with the GPU that draws Color Creator and a few other screens, the Olympus driver and your own OpenVG code, and what we know about raw command lists |
| [Writing a card mod](writing-a-card-mod.md) | how our test loader checks and loads a mod file from the card |


*The public guides and what each one covers.*


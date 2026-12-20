if (__gma().begun) __gma_frame_end();   // the last frame drew nothing (a minimised window)
__gma().begun = true;
__gma_input_events();

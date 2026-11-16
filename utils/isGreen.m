function val = isGreen(vidPath)
vr = VideoReader(vidPath);
if vr.Duration < 0.2 %vr.NumFrames < 5
    error("not a real video less than 5 frames");
end
f = vr.read(5);
if size(f,3) == 3
    r = f(:,:,1);
    g = f(:,:,2);
    b = f(:,:,3);
    if  sum(g(:)) > 10*sum(r(:)) && sum(g(:)) > 1.5*sum(b(:))
        val = true;
    else
        val = false;
    end
else % single layer gray frame
    val = false;
end
end
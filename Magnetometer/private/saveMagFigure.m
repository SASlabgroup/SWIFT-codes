function saveMagFigure(fh,outputfile,folder,mission,sensor,suffix)
%SAVEMAGFIGURE Save a magnetometer calibration figure as a PNG.
%
%   saveMagFigure(fh,outputfile,folder,mission,sensor,suffix)
%
%   fh          figure handle.
%   outputfile  PNG file; if "", <folder>/debug/<mission>_<sensor>_<suffix>.png.
%   suffix      figure kind, e.g. "mag2d".
%
%   Create the output folder if needed.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version, from plotMagCalibration2D/3D

if outputfile == ""
    outputfile = fullfile(folder,"debug",mission + "_" + sensor + "_" + suffix + ".png");
end
outdir = fileparts(outputfile);
if outdir ~= "" && ~isfolder(outdir); mkdir(outdir); end
print(fh,outputfile,'-dpng','-r120')
end

function [cal,records] = plotSIGmagCalibration3D(source,inclination,options)
%PLOTSIGMAGCALIBRATION3D Fit and plot the 3D Signature magnetometer calibration.
%
%   [cal,records] = plotSIGmagCalibration3D(source,inclination,Name=Value)
%
%   source       SWIFT mission folder, or a SWIFT .mat file in it.
%                Signature burst files (*_SIG_ddMmmyyyy_HH_SS.mat) are found
%                below the folder.
%   inclination  local magnetic inclination, deg (e.g. WMM).
%
%   Fit the raw Signature magnetometer in the body frame (loadSIGmagRecords) and plot it
%   against the onboard heading with plotMagCalibration3D, which takes the name-value options
%   (Declination, Breaks, Window, Step, SWIFTfile, OutputFile). The accelerometer direction
%   points up (readSIGmag), so fit with -inclination. Save the figure to
%   <folder>/debug/<mission>_Signature_mag3d.png by default.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

arguments
    source (1,1) string
    inclination (1,1) double
    options.Declination (1,1) double = 0
    options.Breaks double = []
    options.Window (1,1) double = 24.84/24
    options.Step (1,1) double = 3/24
    options.SWIFTfile string = ""
    options.OutputFile string = ""
end

% Accept a file in the mission folder as well as the folder
folder = source;
if isfile(source); folder = fileparts(source); end
records = loadSIGmagRecords(folder);
args = namedargs2cell(options);   % pass the options on as Name,Value pairs
cal = plotMagCalibration3D(records,folder,-inclination,args{:}, ...
    Sensor="Signature",Reference="onboard heading");
end

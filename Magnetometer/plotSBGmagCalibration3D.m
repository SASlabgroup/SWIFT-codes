function [cal,records] = plotSBGmagCalibration3D(source,inclination,options)
%PLOTSBGMAGCALIBRATION3D Fit and plot the 3D SBG magnetometer calibration.
%
%   [cal,records] = plotSBGmagCalibration3D(source,inclination,Name=Value)
%
%   source       SWIFT mission folder, or a SWIFT .mat file in it. Raw
%                *_SBG_*.mat records are found below the folder.
%   inclination  local magnetic inclination, deg (e.g. WMM).
%
%   Fit the SBG Mag log in the body frame (loadSBGmagRecords; down vectors from the EKF
%   roll/pitch, NED) and plot it against the EKF yaw with plotMagCalibration3D, which takes the
%   name-value options (Declination, Breaks, Window, Step, SWIFTfile, OutputFile). Save the
%   figure to <folder>/debug/<mission>_SBG_mag3d.png by default.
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
records = loadSBGmagRecords(folder);
args = namedargs2cell(options);   % pass the options on as Name,Value pairs
cal = plotMagCalibration3D(records,folder,inclination,args{:});
end

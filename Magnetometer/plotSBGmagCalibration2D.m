function [cal,records] = plotSBGmagCalibration2D(source,options)
%PLOTSBGMAGCALIBRATION2D Fit and plot the 2D (levelled) SBG magnetometer calibration.
%
%   [cal,records] = plotSBGmagCalibration2D(source,Name=Value)
%
%   source  SWIFT mission folder, or a SWIFT .mat file in it. Raw
%           *_SBG_*.mat records are found below the folder.
%
%   Level the SBG Mag log with the EKF roll/pitch (loadSBGmagRecords) and plot the fit against
%   the EKF yaw with plotMagCalibration2D, which takes the name-value options (Declination,
%   Breaks, Window, Step, SWIFTfile, OutputFile). Save the figure to
%   <folder>/debug/<mission>_SBG_mag2d.png by default.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

arguments
    source (1,1) string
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
cal = plotMagCalibration2D(records,folder,args{:});
end

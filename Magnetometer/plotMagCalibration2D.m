function cal = plotMagCalibration2D(records,folder,options)
%PLOTMAGCALIBRATION2D Fit and plot the 2D (levelled) calibration of a magnetometer.
%
%   cal = plotMagCalibration2D(records,folder,Name=Value)
%
%   records  magnetometer records of one mission (loadSBGmagRecords, loadSIGmagRecords): time
%            (slot time, datenum), m_in_body and level_in_body (cell arrays of field samples
%            and the unit vertical axis, in the sensor body frame) and yaw (record-mean heading
%            the sensor reports, deg).
%   folder   mission folder; its name labels the figure.
%   cal      calibration from fitMagCalibration2D.
%
%   Name-value options:
%     Sensor        sensor name for labels and the file name (default "SBG").
%     Reference     name of the reported heading in records.yaw (default "EKF yaw").
%     Declination   local magnetic declination, deg east (default 0, so headings are magnetic).
%     Breaks        times of known changes in the magnetic environment, e.g. battery changes
%                   (default none).
%     Window, Step  fit window length and spacing, days (default 24.84 h, 3 h).
%     SWIFTfile     SWIFT .mat with lat/lon for the watch-circle check (default: *_L4.mat in
%                   the folder, if any).
%     OutputFile    figure file (default <folder>/debug/<mission>_<Sensor>_mag2d.png).
%
%   Level the field with the vertical axis (levelMagField), fit fitMagCalibration2D and plot:
%   the levelled horizontal field with the fitted hard-iron centers; the corrected field on the
%   unit circle; the centers per window; the record-mean heading against the reported heading
%   and the watch-circle bearing; the heading minus the watch bearing by watch-circle lobe; the
%   calibrated minus the reported heading (for the SBG, the yaw anchor offset); and the
%   horizontal field magnitude, which a correct calibration holds constant.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

arguments
    records struct
    folder (1,1) string
    options.Sensor (1,1) string = "SBG"
    options.Reference (1,1) string = "EKF yaw"
    options.Declination (1,1) double = 0
    options.Breaks double = []
    options.Window (1,1) double = 24.84/24
    options.Step (1,1) double = 3/24
    options.SWIFTfile string = ""
    options.OutputFile string = ""
end

[~,mission] = fileparts(folder);
nrec = numel(records.time);

% Level each record and fit the calibration to the horizontal field
mh_in_level = cell(nrec,1);
for irec = 1:nrec
    m_in_level = levelMagField(records.m_in_body{irec},records.level_in_body{irec});
    mh_in_level{irec} = m_in_level(:,1:2);
end
cal = fitMagCalibration2D(records.time,mh_in_level,options.Window,options.Step,options.Breaks);

% Correct each record and compute its mean heading and horizontal magnitude
mh_cal_in_level = cell(nrec,1);
heading = NaN(nrec,1);
magnitude = NaN(nrec,1);
for irec = 1:nrec
    [c_in_level,S] = magCalibrationAt(cal,records.time(irec));
    mh_cal = (mh_in_level{irec} - c_in_level)*S';      % S is symmetric
    mh_cal_in_level{irec} = mh_cal;
    heading(irec) = meandir(atan2d(-mh_cal(:,2),mh_cal(:,1))) + options.Declination;
    magnitude(irec) = mean(vecnorm(mh_cal,2,2));
end
magnitude = magnitude/median(magnitude,'omitnan');
anchoroffset = mod(heading-records.yaw+180,360)-180;   % wrapped to [-180, 180)

[watchtime,watch,recordwatch,lobeA] = watchValidation(folder,options.SWIFTfile,records.time);

%% Figure
fh = figure('Color','w','Position',[30 30 1500 1000]);
layout = tiledlayout(3,3,'TileSpacing','compact');
timelimits = [min(records.time) max(records.time)];
mh_all = vertcat(mh_in_level{:});
mh_cal_all = vertcat(mh_cal_in_level{:});
shown = round(linspace(1,size(mh_all,1),min(20000,size(mh_all,1))));   % at most 20000 points

nexttile(1)
plot(mh_all(shown,1),mh_all(shown,2),'.','Color',[0.6 0.6 0.6],'MarkerSize',1); hold on
plot(cal.hardiron(:,1),cal.hardiron(:,2),'r.','MarkerSize',8)
plot(0,0,'k+','MarkerSize',12,'LineWidth',2)
axis equal; grid on; xlabel('X (levelled)'); ylabel('Y (levelled)')
setPercentileLimits([mh_all; 0 0])
title('levelled horizontal field; centers per window (red)')

nexttile(4)
unitfield = mh_cal_all(shown,:)./median(vecnorm(mh_cal_all,2,2));
plot(unitfield(:,1),unitfield(:,2),'.','Color',[0.3 0.5 0.8],'MarkerSize',1); hold on
theta = linspace(0,2*pi,200);
plot(cos(theta),sin(theta),'r'); plot(0,0,'k+','MarkerSize',12,'LineWidth',2)
axis equal; grid on; setPercentileLimits([unitfield; 0 0])
title(sprintf('corrected field (normalized) on the unit circle; %s',cal.method))

nexttile(7)
plotHardIronTile(cal,timelimits,["c_X" "c_Y"])

nexttile(2,[1 2])
plotHeadingTile(records,heading,watchtime,watch,options,timelimits)

nexttile(5,[1 2])
plotWatchResidual(records.time,heading,recordwatch,lobeA,timelimits)

nexttile(8)
plotByLobe(records.time,anchoroffset,lobeA)
grid on
setDateAxis(timelimits)
ylabel('deg')
title(sprintf('calibrated heading minus %s: median %.1f',options.Reference, ...
    median(anchoroffset,'omitnan')))

nexttile(9)
plotMagnitudeTile(records.time,magnitude,lobeA,timelimits,"horizontal field magnitude / median")

title(layout,mission + ": 2D (levelled) " + options.Sensor + " magnetometer calibration", ...
    'Interpreter','none')
saveMagFigure(fh,options.OutputFile,folder,mission,options.Sensor,"mag2d")
end

function setPercentileLimits(xy)
% Set the axis limits to the 0.5-99.5th percentiles, padded by 10%, so rare spikes do not set
% the scale.
lo = prctile(xy,0.5,1);
hi = prctile(xy,99.5,1);
pad = 0.1*max(hi-lo);
xlim([lo(1)-pad hi(1)+pad]); ylim([lo(2)-pad hi(2)+pad])
end

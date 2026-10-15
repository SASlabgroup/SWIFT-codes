function cal = plotMagCalibration3D(records,folder,inclination,options)
%PLOTMAGCALIBRATION3D Fit and plot the 3D calibration of a magnetometer.
%
%   cal = plotMagCalibration3D(records,folder,inclination,Name=Value)
%
%   records      magnetometer records of one mission (see plotMagCalibration2D).
%   folder       mission folder; its name labels the figure.
%   inclination  magnetic inclination along records.level_in_body, deg: the local (e.g. WMM)
%                value, negated if that axis points up.
%   cal          calibration from fitMagCalibration3D.
%
%   Name-value options: Sensor, Reference, Declination, Breaks, Window, Step, SWIFTfile as in
%   plotMagCalibration2D; OutputFile (default <folder>/debug/<mission>_<Sensor>_mag3d.png).
%
%   Fit fitMagCalibration3D and plot: the raw body-frame field with the fitted ellipsoid and
%   hard-iron track; the corrected field on the unit sphere; the hard iron per window; the
%   record-mean heading against the reported heading and the watch-circle bearing; the heading
%   minus the watch bearing by watch-circle lobe; and the inclination and field magnitude,
%   which a correct calibration holds constant.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

arguments
    records struct
    folder (1,1) string
    inclination (1,1) double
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
cal = fitMagCalibration3D(records.time,records.m_in_body,records.level_in_body, ...
    options.Window,options.Step,options.Breaks,inclination);

% Correct each record and compute its mean heading, inclination and magnitude
nrec = numel(records.time);
m_cal_in_body = cell(nrec,1);
heading = NaN(nrec,1);
recordinclination = NaN(nrec,1);
magnitude = NaN(nrec,1);
for irec = 1:nrec
    [c_in_body,S] = magCalibrationAt(cal,records.time(irec));
    m_cal = (records.m_in_body{irec} - c_in_body)*S';     % S is symmetric
    m_cal_in_body{irec} = m_cal;
    m_cal_in_level = levelMagField(m_cal,records.level_in_body{irec});
    heading(irec) = meandir(atan2d(-m_cal_in_level(:,2),m_cal_in_level(:,1))) + ...
        options.Declination;
    recordinclination(irec) = mean(atan2d(m_cal_in_level(:,3), ...
        hypot(m_cal_in_level(:,1),m_cal_in_level(:,2))));
    magnitude(irec) = mean(vecnorm(m_cal,2,2));
end
magnitude = magnitude/median(magnitude,'omitnan');

[watchtime,watch,recordwatch,lobeA] = watchValidation(folder,options.SWIFTfile,records.time);

%% Figure
fh = figure('Color','w','Position',[30 30 1500 1000]);
layout = tiledlayout(3,3,'TileSpacing','compact');
timelimits = [min(records.time) max(records.time)];
m_all = vertcat(records.m_in_body{:});
m_cal_all = vertcat(m_cal_in_body{:});
shown = round(linspace(1,size(m_all,1),min(20000,size(m_all,1))));   % at most 20000 points

nexttile(1)
plot3(m_all(shown,1),m_all(shown,2),m_all(shown,3),'.','Color',[0.6 0.6 0.6],'MarkerSize',1)
hold on
plotFittedEllipsoids(cal)
axis equal; grid on; view(35,20)
xlabel('m_x'); ylabel('m_y'); zlabel('m_z')
title('raw body-frame field; fit (mid window), centers (red)')

nexttile(4)
unitfield = m_cal_all(shown,:)./median(vecnorm(m_cal_all,2,2));
plot3(unitfield(:,1),unitfield(:,2),unitfield(:,3),'.','Color',[0.3 0.5 0.8],'MarkerSize',1)
hold on
[sx,sy,sz] = sphere(24);
surf(sx,sy,sz,'FaceAlpha',0,'EdgeColor',[0.7 0.7 0.7],'EdgeAlpha',0.4)
axis equal; grid on; view(35,20)
title('corrected field (normalized) on the unit sphere')

nexttile(7)
plotHardIronTile(cal,timelimits,["c_x" "c_y" "c_z"])

nexttile(2,[1 2])
plotHeadingTile(records,heading,watchtime,watch,options,timelimits)

nexttile(5,[1 2])
plotWatchResidual(records.time,heading,recordwatch,lobeA,timelimits)

nexttile(8)
plotByLobe(records.time,recordinclination,lobeA)
yline(inclination,'k--')
ylim(inclination + [-15 15]); grid on
setDateAxis(timelimits)
ylabel('deg')
title(sprintf('inclination: mean %.1f, sd %.1f (target %.1f dashed)', ...
    mean(recordinclination,'omitnan'),std(recordinclination,'omitnan'),inclination))

nexttile(9)
plotMagnitudeTile(records.time,magnitude,lobeA,timelimits, ...
    "field magnitude / median (should be 1)")

title(layout,mission + ": inclination-constrained 3D " + options.Sensor + ...
    " magnetometer calibration",'Interpreter','none')
saveMagFigure(fh,options.OutputFile,folder,mission,options.Sensor,"mag3d")
end

function plotFittedEllipsoids(cal)
% Plot the fitted surface of the middle window of each segment, S^-1*(unit sphere) + c, and
% the hard-iron track.
[sx,sy,sz] = sphere(24);
for iseg = unique(cal.segment)'
    in = find(cal.segment == iseg);
    middle = in(ceil(numel(in)/2));
    surface = (cal.softiron(:,:,middle)\[sx(:) sy(:) sz(:)]')' + cal.hardiron(middle,:);
    surf(reshape(surface(:,1),size(sx)),reshape(surface(:,2),size(sx)), ...
        reshape(surface(:,3),size(sx)),'FaceColor','r','FaceAlpha',0.05, ...
        'EdgeColor',[0.85 0.3 0.3],'EdgeAlpha',0.3)
    plot3(cal.hardiron(in,1),cal.hardiron(in,2),cal.hardiron(in,3),'r.-','MarkerSize',8)
end
end

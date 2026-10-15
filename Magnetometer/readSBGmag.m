function [m_in_sbg,down_in_sbg,yaw] = readSBGmag(sbgData)
%READSBGMAG Read the healthy SBG magnetometer samples with the EKF attitude.
%
%   [m_in_sbg,down_in_sbg,yaw] = readSBGmag(sbgData)
%
%   sbgData      SBG burst struct with Mag and EkfEuler logs.
%   m_in_sbg     Mag samples in the SBG body frame (n x 3), as logged (already corrected by the
%                onboard calibration, if any).
%   down_in_sbg  unit down vectors in the SBG body frame from the EKF roll/pitch at the mag
%                samples (NED convention).
%   yaw          EKF yaw at the mag samples, deg.
%
%   Keep a sample if the mag status passes (X/Y/Z BIT, in range, calibration OK; sbgECom 5.8
%   sbgEComLogMag.h) and the values are finite and plausible: some records contain corrupt
%   finite Euler angles (e.g. 1e21 rad) and mag values (e.g. 1e37) that pass the status flags.
%   Unwrap the SBG time stamps (unwrapSBGtime) so that an SBG left running between bursts is
%   timed correctly.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

m_in_sbg = zeros(0,3);
down_in_sbg = zeros(0,3);
yaw = zeros(0,1);
if ~all(isfield(sbgData,{'Mag','EkfEuler'})); return; end
sbgData = unwrapSBGtime(sbgData);   % unique() below would reorder a mid-burst wrap
ekf = sbgData.EkfEuler;
mag = sbgData.Mag;

% Drop corrupt Euler angles, then keep unique sample times for interp1
euler = double([ekf.roll(:) ekf.pitch(:) ekf.yaw(:)]);   % rad
good = all(abs(euler) <= pi,2);
[ekftime,ekfrow] = unique(double(ekf.time_stamp(good))/1e6);
euler = euler(good,:);
euler = euler(ekfrow,:);
[magtime,magrow] = unique(double(mag.time_stamp(:))/1e6);
if numel(ekftime) < 2 || numel(magtime) < 2; return; end
field = double([mag.mag_x(:) mag.mag_y(:) mag.mag_z(:)]);   % SBG body frame
field = field(magrow,:);
status = uint16(mag.mag_status(:));
status = status(magrow);

% Interpolate the attitude to the mag sample times
roll = circularInterp(ekftime,euler(:,1),magtime);
pitch = interp1(ekftime,euler(:,2),magtime);
heading = rad2deg(circularInterp(ekftime,euler(:,3),magtime));
% Take the NED down axis in the SBG body frame: the third row of
% ned_R_sbg = rotz(yaw)*roty(pitch)*rotx(roll) (Z-Y-X Euler), independent of yaw
down = [-sin(pitch) sin(roll).*cos(pitch) cos(roll).*cos(pitch)];

valid = isHealthyMagStatus(status) & all(abs(field) < 10,2) & ...
    all(isfinite([field down heading]),2);
m_in_sbg = field(valid,:);
down_in_sbg = down(valid,:);
yaw = heading(valid);
end

function tf = isHealthyMagStatus(status)
% Return true where the X/Y/Z magnetometer BIT, in-range and calibration-OK bits are all set.
required = uint16(2^0+2^1+2^2+2^6+2^8);
tf = bitand(status,required) == required;
end

function angleout = circularInterp(time,angle,newtime)
% Interpolate an angle (rad) as a unit vector so that it does not jump at +/-pi.
angleout = atan2(interp1(time,sin(angle),newtime),interp1(time,cos(angle),newtime));
end

function records = loadSBGmagRecords(folder,nsample)
%LOADSBGMAGRECORDS Read the magnetometer samples of every SBG record under a folder.
%
%   records = loadSBGmagRecords(folder,nsample)
%
%   folder   SWIFT mission folder, searched recursively for *_SBG_*.mat.
%   nsample  samples kept per record, evenly spaced (default 100).
%
%   records  time, m_in_body, level_in_body, yaw and file as in loadMagRecords: field samples
%            and down vectors (EKF roll/pitch) in the SBG body frame and the record-mean EKF
%            yaw (readSBGmag).
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

if nargin < 2; nsample = 100; end
files = dir(fullfile(folder,'**','*_SBG_*.mat'));
records = loadMagRecords(files,'sbgData',@readSBGmag,nsample);
end

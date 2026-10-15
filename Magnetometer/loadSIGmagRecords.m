function records = loadSIGmagRecords(folder,nsample)
%LOADSIGMAGRECORDS Read the magnetometer samples of every Signature burst under a folder.
%
%   records = loadSIGmagRecords(folder,nsample)
%
%   folder   SWIFT mission folder, searched recursively for *_SIG_ddMmmyyyy_HH_SS.mat burst
%            files.
%   nsample  samples kept per record, evenly spaced (default 100).
%
%   records  time, m_in_body, level_in_body, yaw and file as in loadMagRecords: raw field
%            samples and up vectors (accelerometer) in the Signature body frame and the
%            record-mean onboard heading (readSIGmag).
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version

if nargin < 2; nsample = 100; end
files = dir(fullfile(folder,'**','*_SIG_*.mat'));
% Keep the burst files only, not the processed or echogram products. A burst name ends in
% _SIG_ddMmmyyyy_HH_SS.mat:
%   _SIG_                    the Signature sensor tag
%   \d{2}[A-Za-z]{3}\d{4}    date, e.g. 18Jun2025
%   _\d{2}_\d{2}             hour and 10-minute slot, e.g. _20_01
%   \.mat$                   the extension, at the very end ($), so mission products
%                            (<mission>_SIG.mat, _SIG_HPR.mat) and names with a suffix after
%                            the slot do not match
% 'once' gives [] for a non-matching name; cellfun(@isempty,...) tests each name.
isburst = ~cellfun(@isempty,regexp({files.name}, ...
    '_SIG_\d{2}[A-Za-z]{3}\d{4}_\d{2}_\d{2}\.mat$','once'));
records = loadMagRecords(files(isburst),'avg',@readSIGmag,nsample);
end

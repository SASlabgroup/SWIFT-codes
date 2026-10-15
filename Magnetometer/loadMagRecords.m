function records = loadMagRecords(files,variable,reader,nsample)
%LOADMAGRECORDS Read the magnetometer samples of a set of burst files into records.
%
%   records = loadMagRecords(files,variable,reader,nsample)
%
%   files     burst files (dir struct); AppleDouble ._ files are ignored, and if a slot has a
%             partial and a full copy, only the largest is read.
%   variable  name of the variable to load from each file (e.g. 'sbgData', 'avg').
%   reader    function handle, [m_in_body,level_in_body,yaw] = reader(loaded variable), e.g.
%             @readSBGmag or @readSIGmag.
%   nsample   samples kept per record, evenly spaced.
%
%   records.time           nominal slot time of each record (burstNameToDatenum), sorted.
%   records.m_in_body      cell array of field samples in the sensor body frame.
%   records.level_in_body  cell array of the unit vertical axis in that frame.
%   records.yaw            record-mean heading the sensor reports, deg.
%   records.file           source file (string).
%
%   Skip files without the variable, with fewer than 10 samples, or with no slot in the name.
%   Use a parallel pool if one is open.
%
% Changelog:
% M. LeClair w/ claude, Oct 2026: first version, from loadSBGmagRecords and loadSIGmagRecords

files = files(~startsWith({files.name},'._'));
% Keep the largest copy of each name: sort by size, then take the first of each name
[~,bysize] = sort([files.bytes],'descend');
files = files(bysize);
[~,first] = unique({files.name},'stable');
files = files(first);

nfile = numel(files);
time = NaN(nfile,1);
m_in_body = cell(nfile,1);
level_in_body = cell(nfile,1);
yaw = NaN(nfile,1);
parfor ifile = 1:nfile
    loaded = load(fullfile(files(ifile).folder,files(ifile).name),variable);
    if ~isfield(loaded,variable); continue; end
    [m,level,heading] = reader(loaded.(variable));
    nvalid = size(m,1);
    if nvalid < 10; continue; end
    keep = round(linspace(1,nvalid,min(nsample,nvalid)));
    m_in_body{ifile} = m(keep,:);
    level_in_body{ifile} = level(keep,:);
    yaw(ifile) = meandir(heading(keep));
    time(ifile) = burstNameToDatenum(files(ifile).name);
end

% Drop the skipped files and sort the rest by time
valid = isfinite(time);
[records.time,order] = sort(time(valid));
m_in_body = m_in_body(valid);
level_in_body = level_in_body(valid);
yaw = yaw(valid);
names = string(fullfile({files.folder},{files.name}))';
names = names(valid);
records.m_in_body = m_in_body(order);
records.level_in_body = level_in_body(order);
records.yaw = yaw(order);
records.file = names(order);
end

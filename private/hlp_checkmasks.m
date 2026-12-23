function [signal,stale] = hlp_checkmasks(signal)
% Remove clean_channel_mask and clean_sample_mask when they no longer match the data size.
% [Signal,Stale] = hlp_checkmasks(Signal)
%
% In:
%   Signal : EEGLAB dataset structure
%
% Out:
%   Signal : dataset with any out-of-date mask removed from Signal.etc
%   Stale  : 1x2 logical vector; stale(1): channel mask removed, stale(2): sample mask removed

% Copyright (C) Swartz Center for Computational Neuroscience, UCSD
%
% This program is free software; you can redistribute it and/or modify it under the terms of the GNU
% General Public License as published by the Free Software Foundation; either version 2 of the
% License, or (at your option) any later version.
%
% This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without
% even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
% General Public License for more details.
%
% You should have received a copy of the GNU General Public License along with this program; if not,
% write to the Free Software Foundation, Inc., 59 Temple Place, Suite 330, Boston, MA  02111-1307
% USA

stale = [false false];
if ~isstruct(signal) || ~isfield(signal,'data') || ~isfield(signal,'etc') ...
        || ~isstruct(signal.etc) || isempty(signal.etc)
    return;
end

if isfield(signal.etc,'clean_channel_mask')
    nkeep = nnz(signal.etc.clean_channel_mask);
    nchans = size(signal.data,1);
    if nkeep ~= nchans
        fprintf('Warning: EEG.etc.clean_channel_mask keeps %d channels but the data have %d. It is out of date and is removed (a new one is started).\n',nkeep,nchans);
        signal.etc = rmfield(signal.etc,'clean_channel_mask');
        stale(1) = true;
    end
end

if isfield(signal.etc,'clean_sample_mask')
    nkeep = nnz(signal.etc.clean_sample_mask);
    nsamps = size(signal.data,2)*size(signal.data,3);
    if nkeep ~= nsamps
        fprintf('Warning: EEG.etc.clean_sample_mask keeps %d samples but the data have %d. It is out of date and is removed (a new one is started).\n',nkeep,nsamps);
        signal.etc = rmfield(signal.etc,'clean_sample_mask');
        stale(2) = true;
    end
end

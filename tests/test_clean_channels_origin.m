function test_clean_channels_origin
% A position at (0, 0, 0) should be treated as missing (#59).

plugin_dir = fileparts(fileparts(mfilename('fullpath')));
assert(strcmp(fileparts(which('clean_channels')), plugin_dir), ...
    'clean_channels on path is not from the tested plugin folder');
assert(~isempty(which('eeglab')), ...
    'Add EEGLAB to the path and run eeglab nogui before this test');

sample_dir = fullfile(fileparts(which('eeglab')), 'sample_data');
evalc('EEG0 = pop_loadset(''filename'', ''eeglab_data.set'', ''filepath'', sample_dir);');
labels = {EEG0.chanlocs.labels};
evalc('[~, removed] = clean_channels(EEG0);');
assert(isequal(labels(removed), {'EOG1', 'P8'}));

channels = {'Cz', 'F4'};
expected = {{'EOG1', 'P8'}, {'EOG2', 'FC5', 'P8'}};
for k = 1:numel(channels)
    idx = find(strcmp(labels, channels{k}));
    A = EEG0;
    B = EEG0;
    [A.chanlocs(idx).X, A.chanlocs(idx).Y, A.chanlocs(idx).Z] = deal(0);
    [B.chanlocs(idx).X, B.chanlocs(idx).Y, B.chanlocs(idx).Z] = deal([]);
    evalc('[outA, removedA] = clean_channels(eeg_checkset(A));');
    evalc('[outB, removedB] = clean_channels(eeg_checkset(B));');
    assert(isequal(removedA, removedB), [channels{k} ': removed channels differ']);
    assert(isequal(outA.data, outB.data), [channels{k} ': data differ']);
    assert(isequal(labels(removedA), expected{k}));
end

[EEG0.chanlocs.X, EEG0.chanlocs.Y, EEG0.chanlocs.Z] = deal(0);
try
    evalc('clean_channels(eeg_checkset(EEG0));');
    error('Expected clean_channels to reject all positions at the origin.');
catch err
    assert(strcmp(err.identifier, 'clean_channels:bad_chanlocs'), err.message);
end
disp('test_clean_channels_origin passed');
end

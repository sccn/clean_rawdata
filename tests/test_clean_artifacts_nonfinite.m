function test_clean_artifacts_nonfinite
% Run with EEGLAB and this plugin on the path.
disp(which('clean_artifacts'));
if isempty(which('eeglab'))
    error('Add EEGLAB to the path and run eeglab nogui before this test.');
end
sample = fullfile(fileparts(which('eeglab')), 'sample_data', 'eeglab_data.set');
EEG = pop_loadset('filename', sample);
label = EEG.chanlocs(5).labels;

bad = EEG;
bad.data(5,1000) = NaN;
bad = eeg_checkset(bad);
try
    clean_artifacts(bad);
    error('Expected clean_artifacts to reject NaN.');
catch err
    assert(strcmp(err.identifier, 'clean_artifacts:nonfinite_data'), err.message);
    assert(~isempty(strfind(err.message, label)), err.message);
end
try
    pop_clean_rawdata(bad, 'BurstCriterion', 20);
    error('Expected pop_clean_rawdata to reject NaN.');
catch err
    assert(strcmp(err.identifier, 'clean_artifacts:nonfinite_data'), err.message);
end

ignored = clean_artifacts(bad, 'channels_ignore', {label});
row = strcmp({ignored.chanlocs.labels}, label);
assert(nnz(isnan(ignored.data)) == 1 && isnan(ignored.data(row,1000)));
assert(~any(isinf(ignored.data(:))));

bad.data(5,1000) = Inf;
bad = eeg_checkset(bad);
try
    clean_artifacts(bad);
    error('Expected clean_artifacts to reject Inf.');
catch err
    assert(strcmp(err.identifier, 'clean_artifacts:nonfinite_data'), err.message);
end

flat = EEG;
flat.data(5,:) = 0;
flat = eeg_checkset(flat);
clean = clean_artifacts(flat);
assert(all(isfinite(clean.data(:))));
assert(~any(strcmp({clean.chanlocs.labels}, label)));

gap = EEG;
gap.data(:,1000:1256) = 0;
gap = eeg_checkset(gap);
clean = clean_artifacts(gap);
assert(~isempty(clean.data) && all(isfinite(clean.data(:))));
disp('test_clean_artifacts_nonfinite passed');
end

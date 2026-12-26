function test_clean_artifacts_distance
% Both spellings of Euclidean must select the same ASR method (#71).
oldrng = rng(1);
restore = onCleanup(@() rng(oldrng));
EEG = eeg_emptyset;
EEG.srate = 100;
EEG.data = 10*randn(4, 3000);
EEG.data(:, 1001:1100) = 40*EEG.data(:, 1001:1100);
EEG = eeg_checkset(EEG);
opts = {'FlatlineCriterion', 'off', 'ChannelCriterion', 'off', 'LineNoiseCriterion', 'off', ...
    'Highpass', 'off', 'BurstCriterion', 5, 'WindowCriterion', 'off', 'BurstRejection', 'off'};

euclidean = clean_asr(EEG, 5, [], [], [], 0.075, [-Inf 5.5], [], [], false, 64);
riemannian = clean_asr(EEG, 5, [], [], [], 0.075, [-Inf 5.5], [], [], true, 64);
assert(~isequal(euclidean.data, riemannian.data), 'ASR references must differ');

result = pop_clean_rawdata(EEG, opts{:});
assert(isequal(result.data, euclidean.data), 'Expected Euclidean ASR by default');
for distance = {'Euclidian', 'Euclidean', 'eUcLiDeAn'}
    result = pop_clean_rawdata(EEG, opts{:}, 'Distance', distance{1});
    assert(isequal(result.data, euclidean.data), 'Expected Euclidean ASR for %s', distance{1});
end
result = pop_clean_rawdata(EEG, opts{:}, 'Distance', 'Riemannian');
assert(isequal(result.data, riemannian.data), 'Expected Riemannian ASR');
disp('test_clean_artifacts_distance passed')

#!/bin/bash
#SBATCH --job-name=v56_launch
#SBATCH --account=avery
#SBATCH --qos=avery
#SBATCH --partition=hpg-default
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=96:00:00
#SBATCH --output=logs_v56/submit_v56.log
#SBATCH --error=logs_v56/submit_v56.log

# v56: re-skim after the 2026-12-04 v14 index (nanoindex_v14_HVV_private.json): 18 datasets, 44 dataset-channels.
#   - 12 x 2023BPix HVV signal (regenerated; the old files were the wrong process) -> Sig, replaces v40's.
#   - 6 data samples whose duplicate CRAB tasks the new index removes (v42 read both copies) -> their v42
#     channels (JetMET: 4 x 0Lep; Muon/EGamma: 6 lepton channels), replaces v42's 32 dataset-channels.
# Groups v14_*_reindex1204 (vbsvvh_v14.REINDEX_1204). Production binary bc0fbfe8 / tarball 05555134.
# Old outputs and task dirs are moved to _superseded_hvv-reindex-20261204/ and v56 is linked in after validation.
# Runs on a compute node, never a login node.

cd /blue/avery/p.chang/work/skim/NanoTools_/skimmer
source setup.sh el9 > /dev/null 2>&1
cd condor
export PYTHONPATH=$PWD/ProjectMetis:$PYTHONPATH
export X509_USER_PROXY=$HOME/private/x509_proxy
export X509_CERT_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/certificates
export X509_VOMS_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/vomsdir

SAMPLES="v14_2022EE_data_reindex1204,v14_2023_data_reindex1204,v14_2023BPix_data_reindex1204,v14_2023BPix_sig_reindex1204"

echo "host=$(hostname)  start=$(date)"
echo "=== GATE: staged inputs exist ==="
python3 -u check_staged_paths.py > logs_v56/check_staged_v56.log 2>&1; rc=$?
tail -3 logs_v56/check_staged_v56.log
if [ "$rc" -ne 0 ]; then echo "STAGED-PATH CHECK FAILED -- refusing to submit"; exit 1; fi
echo "=== GATE: dry run ==="
python3 -u submit.py --samples "${SAMPLES}" --version v56 \
    --pack-size 6 --dry-run > logs_v56/dryrun_gate_v56.log 2>&1
rc=$?
echo "dry-run rc=${rc}"
grep -E "^=== Group" logs_v56/dryrun_gate_v56.log
echo "  datasets: $(grep -c '^  --- /' logs_v56/dryrun_gate_v56.log)"
if [ "$rc" -ne 0 ]; then
    echo "DRY RUN FAILED -- refusing to submit"
    grep -A6 Traceback logs_v56/dryrun_gate_v56.log | head -12
    exit 1
fi

echo "=== REAL SUBMISSION ==="
python3 -u submit.py --samples "${SAMPLES}" --version v56 \
    --pack-size 6 --cpus-per-subjob 1
echo "V56_RC=$?  end=$(date)"

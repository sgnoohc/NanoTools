#!/bin/bash
#SBATCH --job-name=v60_launch
#SBATCH --account=avery
#SBATCH --qos=avery
#SBATCH --partition=hpg-default
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=96:00:00
#SBATCH --output=logs_v60/submit_v60.log
#SBATCH --error=logs_v60/submit_v60.log

# v60: v59 again with binary 88f7b517 (tarball 16f6f889): every official-NanoAODv12 dataset of the ZZZ request (v57's
# 2022/2023: 47 data + 160 MC; v58's 9 ext1), writing Jet_jetId = stored ID + JME v12 correction AND, new since v59,
# the renamed original Jet_jetId_v12 with a consistent leaf title (Arbusto::applyRenames; collaborator report
# 2026-12-11: name Jet_jetId_v12 but leaf title Jet_jetId[nJet]). v59 was stopped at 382/748 for this. 4LepExtra.
# Replaces v57/v58's v12 links in v54.
# Runs on a compute node, never a login node.

cd /blue/avery/p.chang/work/skim/NanoTools_/skimmer
source setup.sh el9 > /dev/null 2>&1
cd condor
export PYTHONPATH=$PWD/ProjectMetis:$PYTHONPATH
export X509_USER_PROXY=$HOME/private/x509_proxy
export X509_CERT_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/certificates
export X509_VOMS_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/vomsdir

SAMPLES="run3_data_2223_v12,run3_bkg_2223_v12,run3_bkg_2223_v12_ext1"
CH=4LepExtra

echo "host=$(hostname)  start=$(date)"
echo "=== GATE: dry run ==="
python3 -u submit.py --samples "${SAMPLES}" --channels ${CH} --version v60 \
    --pack-size 6 --dry-run > logs_v60/dryrun_gate_v60.log 2>&1
rc=$?
echo "dry-run rc=${rc}"
grep -E "^=== Group" logs_v60/dryrun_gate_v60.log
echo "  datasets: $(grep -c '^  --- /' logs_v60/dryrun_gate_v60.log)"
if [ "$rc" -ne 0 ]; then
    echo "DRY RUN FAILED -- refusing to submit"
    grep -A6 Traceback logs_v60/dryrun_gate_v60.log | head -12
    exit 1
fi

echo "=== REAL SUBMISSION ==="
python3 -u submit.py --samples "${SAMPLES}" --channels ${CH} --version v60 \
    --pack-size 6 --cpus-per-subjob 1
echo "V60_RC=$?  end=$(date)"

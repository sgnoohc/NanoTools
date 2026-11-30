#!/bin/bash
#SBATCH --job-name=v55_launch
#SBATCH --account=avery
#SBATCH --qos=avery
#SBATCH --partition=hpg-default
#SBATCH --cpus-per-task=2
#SBATCH --mem=8G
#SBATCH --time=96:00:00
#SBATCH --output=logs_v55/submit_v55.log
#SBATCH --error=logs_v55/submit_v55.log

# v55: Summer24 GluGluZH-Hto2Z_Fil-4L (gg->ZH, H->ZZ->4L; new group run3_bkg_ggzh4l) with the v54
# configuration: channel 4LepExtra (4Lep selection + IsoTrack/Photon/TrigObj), same production binary
# (bc0fbfe8 / tarball 05555134). Linked into VBSVVH_skim_v54 afterwards, plus its Summer24for2025 alias.
# Runs on a compute node, never a login node.

cd /blue/avery/p.chang/work/skim/NanoTools_/skimmer
source setup.sh el9 > /dev/null 2>&1
cd condor
export PYTHONPATH=$PWD/ProjectMetis:$PYTHONPATH
export X509_USER_PROXY=$HOME/private/x509_proxy
export X509_CERT_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/certificates
export X509_VOMS_DIR=/cvmfs/cms.cern.ch/grid/etc/grid-security/vomsdir

SAMPLES="run3_bkg_ggzh4l"
CH=4LepExtra

echo "host=$(hostname)  start=$(date)"
echo "=== GATE: dry run ==="
python3 -u submit.py --samples "${SAMPLES}" --channels ${CH} --version v55 \
    --pack-size 6 --dry-run > logs_v55/dryrun_gate_v55.log 2>&1
rc=$?
echo "dry-run rc=${rc}"
grep -E "^=== Group" logs_v55/dryrun_gate_v55.log
echo "  datasets: $(grep -c '^  --- /' logs_v55/dryrun_gate_v55.log)"
if [ "$rc" -ne 0 ]; then
    echo "DRY RUN FAILED -- refusing to submit"
    grep -A6 Traceback logs_v55/dryrun_gate_v55.log | head -12
    exit 1
fi

echo "=== REAL SUBMISSION ==="
python3 -u submit.py --samples "${SAMPLES}" --channels ${CH} --version v55 \
    --pack-size 6 --cpus-per-subjob 1
echo "V55_RC=$?  end=$(date)"

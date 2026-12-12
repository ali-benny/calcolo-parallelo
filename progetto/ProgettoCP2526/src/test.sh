#!/bin/bash

## how to use:
## 
## ./test.sh <test_type> <number_of_threads> --nodes <optional: num_nodes>

if [ -z "$1" ] || [ -z "$2" ]; then
    echo "Usage: $0 <test_type> <number_of_threads> [--nodes <num_nodes>]"
    echo "Example: $0 omp 4"
	echo "Example: $0 mpi 4 --nodes 2"
    exit 1
fi

if [ "$3" = "--nodes" ] || [ "$3" = "-n" ]; then
    if [ -z "$4" ]; then
        echo "Error: --nodes requires a number of nodes."
        exit 1
    fi
fi

SERIAL_OUT="../results/serial_out1M.txt"

mkdir -p ../results/$1

# Assicurati che i dati di input esistano (tramite Slurm)
if [ ! -f "data1M_noisy.txt" ]; then
    echo "-----* Generating input data via Slurm *-----"
    \rm -f slurm-*.out
    sbatch --wait gen-compile.sh
    cat slurm-*.out
    \rm -f slurm-*.out
fi

# Ottieni e mantieni i risultati della versione seriale di riferimento (tramite Slurm)
if [ ! -f "$SERIAL_OUT" ]; then
    echo "-----* Computing serial reference results via Slurm *-----"
    \rm -f slurm-*.out
    sbatch --wait run-serial-program.sh
    cat slurm-*.out
    \rm -f slurm-*.out
    echo "-----* Serial reference saved in $SERIAL_OUT *-----"
fi

out=("${1}${2}"{0..9})
\rm -f correlogramOut slurm-*.out

echo -e "\n-----* Test $1 with $2 threads completed *-----" | tee -a ../results/$1/execution-time.log
for i in "${out[@]}"
do
	echo "-----* Test $i *-----"
	\rm -f slurm-*.out
	if [ "$1" = "mpi" ]; then
		sbatch --wait -n $2 ${4:+-N $4} run-mpi-program.sh $2 $i
	else
		sbatch --wait run-$1-program.sh $2 $i
	fi
	# if [ "$3" = "--nodes" ] || [ "$3" = "-n" ]; then
	# 	sbatch --wait -N $4 -n $2 run-$1-program.sh $2 $i
	# else
	# 	sbatch --wait run-$1-program.sh $2 $i
	# fi

	# Calcolo accuratezza numerica rispetto ai risultati seriali
	if [ -f "out1M.txt" ] && [ -f "$SERIAL_OUT" ]; then
		ACCURACY=$(awk '
			NR==FNR { a[NR]=$1; next }
			{
				diff = ($1 > a[FNR] ? $1 - a[FNR] : a[FNR] - $1);
				if (diff > max_err) max_err = diff;
				sum_err += diff;
				sum_sq_err += diff * diff;
				count++;
			}
			END {
				if (count > 0) {
					mae = sum_err / count;
					rmse = sqrt(sum_sq_err / count);
					printf "MaxError: %.6e | MAE: %.6e | RMSE: %.6e", max_err, mae, rmse;
				} else {
					printf "N/A";
				}
			}
		' "$SERIAL_OUT" out1M.txt)
		echo "Accuracy: $ACCURACY --" | tee -a ../results/$1/execution-time.log
	else
		echo "Accuracy: [ERROR] out1M.txt non trovato! --" | tee -a ../results/$1/execution-time.log
	fi

	# Stampa il log dell'esecuzione corrente
	if ls slurm-*.out 1> /dev/null 2>&1; then
		cat slurm-*.out | tee -a ../results/$1/execution-time.log
		\rm -f slurm-*.out
	fi

	# Generate Output al primo test del gruppo
	if [[ "$i" == *0 ]] && [ -f "out1M.txt" ]; then
		gnuplot plot.gp
		[ -f "out1M.png" ] && mv out1M.png ../results/$1/$i.png
	fi

	# NOTA: non rimuoviamo out1M.txt tra un'iterazione e l'altra per non invalidare la cache NFS.
	# Verrà semplicemente sovrascritto al test successivo.
	\rm -f correlogramOut
done

# Pulizia finale dopo tutte le iterazioni
\rm -f correlogramOut

echo "-----* Committing Results *-----"
git add ../results
git commit -m "auto: new ${1} results with ${2} threads"

echo "-----* End of Job *-----"

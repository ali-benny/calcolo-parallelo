#!/bin/bash

## how to use:
## 
## ./test.sh <test_type> <number_of_threads>

out=("${1}${2}"{0..9})
\rm -f correlogramOut out1M.*  slurm-*.out

# sbatch --wait gen-compile.sh

if ("../results/$1" | grep -q "$2"); then
	echo "-----* Test $1 with $2 threads already exists *-----"
else
	mkdir -p ../results/$1
fi

for i in "${out[@]}"
do
	echo "-----* Test $i *-----"
	# echo "* Compiling *"
	sbatch --wait run-$1-program.sh $2 $i

	# echo "* Generate Output *"
	if [[ "$i" == *0 ]]; then
		gnuplot plot.gp
		mv out1M.png ../results/$1/$i.png
	fi
	cat slurm-*.out
	\rm -f correlogramOut out1M.* 
done

echo -e "\n-----* Test $1 with $2 threads completed *-----" | tee -a ../results/$1/execution-time.log
cat slurm-*.out | tee -a ../results/$1/execution-time.log
rm -f slurm-*.out

echo "-----* Commiting Results *-----"
git add ../results
git commit -m "auto: new ${1} results with ${2} threads"

echo "-----* End of Job *-----"

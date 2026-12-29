#!/bin/bash

########################### CURATE ##########################
#     Classification of Unmapped Reads, Attribution and     #
#           Transcriptome-based genome Expansion            #
#															#
# Developed by:												#
# 	Ilya Kazhdan, M.Sc Student								#
# 	  Daniel Benhalevy's Lab (LCRB)							#
#     The Schmunis School of Biomedicine & Cancer Research  #
#	  Faculty of Life Sciences								#
#	  Tel Aviv University									#
#															#
# Version: v1.0R4 											#
# License: MIT                                              #
#															#
CURATE_version="v1.0_R4"									#
#############################################################

### Welcome to CURATE! ###
# CURATE (Classification of Unmapped Reads, Attribution, and Transcriptome-based genome Expansion), 
# is a Bash-CLI pipeline that recovers the most abundant sequence fragments from short RNA-seq unmapped reads that 
# are absent from the reference, and iteratively aligns them to remote databases, followed by re-mapping 
# to their retrieved contigs.

# Getting started:
# - Type './CURATE_vX.X -h / -help' in your Terminal to view all parameters you could use.
# - Please also refer to the README.md or to the GitHub repository to learn more about how to use CURATE.
# - Run the helper script 'Run_CURATE_vX.X.sh' with all-in-one template commands

# GitHub Repository: 
# https://github.com/ILYAKAZHDAN/CURATE

# Questions? We've got answers!
# - Post a new Issue here on GitHub:
#   https://github.com/ILYAKAZHDAN/CURATE/issues/new
# - E-mail: ilyakazhdan@mail.tau.ac.il

# ------------------------------------------------------------------------------------------------------------------

##################################################################################################################################
########################################### DANGER ZONE! HIGHLY SENESITIVE CODE AHEAD! ###########################################
##################################################################################################################################
#                                                                                                                                #
#      Unless you know exactly what you are doing, it is NOT advisable to modify ANY lines of code below.                        #
#      Modifying the code could unexpectedly break crucial components that CURATE depends and runs on.                           #
#      You may modify them ONLY if explicitly specified otherwise - and even then, please do so with great caution!              #
#                                                                                                                                #
##################################################################################################################################
##################################################################################################################################
##################################################################################################################################

Job_Stopwatch() {

	if [[ "$1" == "Job" ]]; then
		if [[ "$2" == "Start" ]]; then
			job_start_time=$(date "+%d/%m/%Y, %H:%M:%S")
			job_start_unix=$(date +%s)
			echo "Job started at: ${job_start_time}"

		elif [[ "$2" == "End" ]]; then
			job_end_time=$(date "+%d/%m/%Y, %H:%M:%S")
			job_end_unix=$(date +%s)
			elapsed_sec=$(( job_end_unix - job_start_unix ))

			start_time="$job_start_time"
			end_time="$job_end_time"
		fi

	elif [[ "$1" == *"Sample"* ]]; then
		if [[ "$2" == "Start" ]]; then
			sample_start_time=$(date "+%d/%m/%Y, %H:%M:%S")
			sample_start_unix=$(date +%s)
			echo "$1 started at: ${job_start_time}"
			
		elif [[ "$2" == "End" ]]; then
			sample_end_time=$(date "+%d/%m/%Y, %H:%M:%S")
			sample_end_unix=$(date +%s)
			elapsed_sec=$(( sample_end_unix - sample_start_unix ))
			
			start_time="$sample_start_time"
			end_time="$sample_end_time"
		fi
	fi

	# Check if there is a job or sample stopwatch variable that are set
	if [[ -v job_start_unix || -v sample_start_unix ]]; then
		if [[ "$2" == "End" ]]; then
			# Calculate the Runtime duration in long format
			elapsed_days=$(( elapsed_sec / 86400 ))
			remainder_hrs=$(( (elapsed_sec % 86400) / 3600 ))
			remainder_min=$(( (elapsed_sec % 3600) / 60 ))
			remainder_sec=$(( elapsed_sec % 60 ))

			duration=""

			[[ $elapsed_days -gt 0 ]] && duration+="${elapsed_days} day(s), "
			[[ $remainder_hrs -gt 0 ]] && duration+="${remainder_hrs} hour(s), "
			[[ $remainder_min -gt 0 ]] && duration+="${remainder_min} minute(s), "
			[[ $remainder_sec -gt 0 ]] && duration+="${remainder_sec} second(s) "

			duration="${duration%, }"

			# 2. Replace the LAST comma with " and"
			# This says: find the last ", " and replace it with " and "
			if [[ "$duration" == *","* ]]; then
			    duration="${duration%,* } and${duration##*,}"
			fi

			echo "------------ Time Summary ------------"
			echo " ** For the $1 **"
			echo "  Start time:    ${start_time}"
			echo "  End time:      ${end_time}"
			echo "  Elapsed time:  ${duration}"
			echo "    In seconds:  ${elapsed_sec} sec"
			echo "--------------------------------------"

			if [[ "$1" == "Job" ]]; then
				unset job_end_unix
				unset job_end_time
				unset job_start_unix
				unset job_start_time
			elif [[ "$1" == *"Sample"* ]]; then
				unset sample_end_unix
				unset sample_end_time
				unset sample_start_unix
				unset sample_start_time
			fi
		fi
	fi
}

Startup() {

	### ================ 
	### Startup Function
	### ================

	### Log files

	# Create a temporary file
	temp_log=$(mktemp)

	# All logs (until otherwise specified) will be redirected to temp_log
	# After finishing, switch the log-outputs re-direction
	exec > >(tee -a "$temp_log") 2>&1

	# Safe-check that ensures that the temp file is deleted (if the script fails before GetUserInputs finishes.)
	trap 'rm -f "$temp_log"' EXIT

	### (1) Check that the directory of "parameters.txt" is set up.
	# If not, let the user know about it. 

	CURATE_dir="$(dirname "$(realpath "$0")")"
	if [[ ! -w "$CURATE_dir" || ! -r "$CURATE_dir" ]]; then
		echo "Error >> CURATE needs writing permissions to create an essential 'config.txt' file."
		echo "         Please make sure that the directory where CURATE resides has writing and reading permissions."
		exit 1
	fi

	if [[ ! -f "$CURATE_dir/config.txt" ]]; then
		echo "parameters_txt_dir=\"$CURATE_dir\"" > "$CURATE_dir/config.txt"
	fi

	. "$CURATE_dir/config.txt"

	parameters_txt="$parameters_txt_dir/parameters.txt"
	if [[ -f "$parameters_txt" && -r "$parameters_txt" ]]; then
		. "$parameters_txt"
	else
		Setup "-set_par" ""
	fi

	# Setup "-set_par"

	### (2) Check for missing packages
	# Ensures that all important packages are installed - prior to accepting any user inputs.

	missing_packages=0
	packages=('fastp' 'trimmomatic' 'fastqc' 'blastn' 'STAR' 'samtools' 'bowtie2' 'curl' 'jq')
	for package in "${packages[@]}"; do
		if ! type "$package" &> /dev/null; then
			missing_packages=$((missing_packages + 1))
			if [[ "$package" == "blastn" ]]; then
				package="blast"
			fi
     		echo "* The package '${package}' is missing or uninstalled." >&2
     	fi
	done

	if [[ "$missing_packages" -gt 0 ]]; then
		echo "CURATE >> Detected ${missing_packages} missing package(s)! See more details above ^^"
		echo "          Please make sure to install and activate all of them before running CURATE."
		exit 1
	fi

	# set -e ## DO NOT USE set -e, because it might stop the entire pipeline after STAR Genome Indexing or BLAST. 

	### (3) Check the Bash-shell version
	# Make sure that the user runs GNU Bash 5.0.0 (major release: 5) or higher
	if [[ "${BASH_VERSINFO[0]}" -lt 5 ]]; then
		echo "CURATE >> CURATE supports only GNU Bash 5 or higher - you are currently running an older version $BASH_VERSION"
		echo "          Please update your shell version and then try running again."
		exit 1
	fi

	### (4) Check for Contamination references setup
	if [[ "$cr_setup_dir" == "[None]" ]]; then
		Setup "-cr"
	fi

}

Update_CURATE() {

	if [[ "$1" == "-update" ]]; then
		# Retrieve the latest CURATE version from GitHub (based on the API metadata)
		latest_CURATE_version=$(curl -s "https://api.github.com/repos/ILYAKAZHDAN/CURATE/releases/latest" | grep '"tag_name":' | sed -E 's/.*"([^"]+)".*/\1/')

		# If the user runs the latest version, then they don't need to update 
		if [[ "$latest_CURATE_version" == "$CURATE_version" ]]; then
			echo "CURATE >> You are up to date! You are running the latest CURATE version: ${CURATE_version}"

		# However, if they are running an outdated version - they may update it to the latest one
		else
			echo "------------------ A new CURATE version is now available! ------------------"
			echo ""
			echo "  Current release:     ${CURATE_version}"
			echo "  Latest release:      ${latest_CURATE_version}"
			echo ""
			echo "  We recommend updating to ${latest_CURATE_version} for the latest features,"
			echo "  quality bug fixes, and improved user experience."
			echo ""
			echo "  To proceed, confirm the update by typing 'Y' in the prompt below."
			echo "  However, if you choose to update the entire repository, please go to:"
			echo "  https://github.com/ILYAKAZHDAN/CURATE"
			echo ""
			echo "  Once you confirm the update:"
			echo "  * CURATE will download and set up the [new] 'CURATE_${latest_CURATE_version}.sh' version from GitHub."
			echo "  * CURATE will keep the older (current) version for your reference: 'CURATE_${CURATE_version}.sh'."
			echo "  * 'parameters.txt' file will be backed up to 'parameters_OLD_${CURATE_version}.txt' to avoid data loss."
			echo "    ^^ Directory path: '${parameters_txt_dir}'"
			echo "  * No other files will be modified, changed, added or removed in this process."
			echo "----------------------------------------------------------------------------"
			echo ""

			read -r -p "Would you like to proceed? (Confirm the update) (Y/N): " update_prompt_1

			# If the user intends to proceed with downloading the update
			if [[ "$update_prompt_1" == "Y" ]]; then
				update_prompt_2=""

				while [[ -z "$update_prompt_2" || ! -d "$update_prompt_2" || ! -w "$update_prompt_2" || ! -r "$update_prompt_2" ]]; do

					read -r -e -p "Where should CURATE store its updated 'CURATE_${latest_CURATE_version}.sh' version? : " update_prompt_2
				    
				    if [[ -z "$update_prompt_2" ]]; then
				    	echo "Update Error >> You didn't provide any directory path - please try again."
				    elif [[ ! -d "$update_prompt_2" ]]; then
				        echo "Update Error >> '$update_prompt_2' is not a valid directory. Please make sure it exists and then try again."
				    elif [[ ! -w "$update_prompt_2" || ! -r "$update_prompt_2" ]]; then

				    	update_prompt_2=$(realpath "$update_prompt_2")

					    if [[ ! -w "$update_prompt_2" ]]; then
					        echo "Update Error >> Seems like you lack writing permissions at '$update_prompt_2'"
					    	echo ""
					    fi

					    if [[ ! -r "$update_prompt_2" ]]; then
					        echo "Update Error >> Seems like you lack reading permissions at '$update_prompt_2'"
					    fi
					    echo "Please make sure they are granted to you first and then try again."
					fi
				done

				### Update CURATE:

				update_errors=0

				echo "CURATE Update Assistant >>"
				echo " Downloading the latest release ${latest_CURATE_version} from CURATE's GitHub repository..."
				wget -O "${update_prompt_2}/CURATE_${latest_CURATE_version}.sh" "https://raw.github.com/ILYAKAZHDAN/CURATE/main/CURATE_${latest_CURATE_version}.sh"

				echo " Done! CURATE ${latest_CURATE_version} has been downloaded!"
				echo " It is saved to directory as 'CURATE_${latest_CURATE_version}.sh':"
				echo " >> '${update_prompt_2}'"

				### Automatically set up the new CURATE version:
				## The new CURATE version requires two things to be set up:
				
				## (1) Back up 'parameters.txt' to 'parameters_OLD_[current_old_version].txt'
				if [[ -f "${parameters_txt_dir}/parameters.txt" ]]; then
					cp "${parameters_txt_dir}/parameters.txt" "${parameters_txt_dir}/parameters_OLD_${CURATE_version}.txt"
					echo " * Backed up current 'parameters.txt' to 'parameters_OLD_${CURATE_version}.txt'"
				else
					((update_errors++))
					echo " * ERROR! Failed to backup 'parameters.txt' to 'parameters_OLD_${CURATE_version}.txt', either because it's missing or the directory is invalid."
				fi
				
				## (2) Extended permissions to write, read and execute:
				# For that, CURATE will transfer the current permissions from the current version to the new version
				# So if the current script has "-rwxrw-r--", it will also be extended to the new version
				chmod --reference="$0" "${update_prompt_2}/CURATE_${latest_CURATE_version}.sh"
				echo " * Extended matching script permissions to the new version  (${latest_CURATE_version})'"

				## (3) Set up configuration directory for 'parameters.txt'
				# CURATE can automatically transfer 'parameters_txt_dir' parameter's value to the new version by using "sed"
				sed -i "0,/parameters_txt_dir=\"\[None\]\"/{s|parameters_txt_dir=\"\[None\]\"|parameters_txt_dir=\"$parameters_txt_dir\"|}" "${update_prompt_2}/CURATE_${latest_CURATE_version}.sh"
				echo " * Transferred the saved location of 'parameters.txt' to the new CURATE version (${latest_CURATE_version})"

				echo ""
				if [[ "$update_errors" -eq 0 ]]; then
					echo " Setup is complete! You are ready to use CURATE ${latest_CURATE_version}!"
					echo " Get started by: './CURATE_${latest_CURATE_version}.sh'"
				else
					echo " Setup is partially complete! Found ${update_errors} error(s)."
					echo " Please address the issue(s) mentioned above before using the new version."
					echo " Once addressed, you will be able to use: './CURATE_${latest_CURATE_version}.sh'"
				fi

			else
				echo "Update has been cancelled!"
			fi
		fi
	fi
}

Setup() {

	## Setup "parameters.txt" (-set_par)
	if [[ "$1" == "-set_par" ]]; then
		### NEW VERSION:
		if [[ -n "$2" ]]; then
			new_parameters_txt_dir="$2"

			if [[ -d "$new_parameters_txt_dir" ]]; then
				# Check if CURATE has writing and reading permissions in this directory
				if [[ -w "$new_parameters_txt_dir" && -r "$new_parameters_txt_dir" ]]; then
					if [[ -f "$parameters_txt" ]]; then
						new_parameters_txt_dir=$(realpath "$new_parameters_txt_dir")
						mv "$parameters_txt" "$new_parameters_txt_dir"
						echo "parameters_txt_dir=\"$new_parameters_txt_dir\"" > "$CURATE_dir/config.txt"
						echo "CURATE >> Successfully updated the path of 'parameters.txt':"
						echo "            Old directory: $parameters_txt_dir"
						echo "            New directory: $new_parameters_txt_dir"
					else
						echo "Error >> CURATE cannot update the path of 'parameters.txt' to '$new_parameters_txt_dir'"
						echo "         because according to 'config.txt', 'parameters.txt' doesn't exist at the origin: '$parameters_txt_dir'"
						echo "         Please verify this path: '$parameters_txt_dir/parameters.txt'."
					fi
				else
					echo "Error >> Failed to update the path of 'parameters.txt', because CURATE has insufficient permissions at '${parameters_txt_dir}'."
					echo "         Please make sure you have the following permissions:"

					if [[ ! -w "$new_parameters_txt_dir" ]]; then
						echo "         * Writing permissions"
					fi
					if [[ ! -r "$new_parameters_txt_dir" ]]; then
						echo "         * Reading permissions"
					fi
					exit 1
				fi
			else
				echo "Error >> CURATE can't update the path of 'parameters.txt' to [new directory] '$new_parameters_txt_dir'."
				echo "         Please make sure that your target directory path is valid - and then try again."
			fi

		elif [[ -d "$parameters_txt_dir" ]]; then
			parameters_txt_dir=$(realpath "$parameters_txt_dir")

			if [[ -w "$parameters_txt_dir" && -r "$parameters_txt_dir" ]]; then
				parameters_txt="$parameters_txt_dir/parameters.txt"

	 			if [[ ! -f "$parameters_txt" ]]; then
	 				echo "* 'parameters.txt' is missing from '$parameters_txt_dir'!"
	 				echo "  CURATE has created a new file with the defaults in that directory."
	 				Create_parameters_txt_file
	 			fi

	 			. "$parameters_txt"
	 			echo "* Successfully loaded 'parameters.txt' from '$parameters_txt_dir'!"

			else
				echo "Error >> CURATE has insufficient permissions at '${parameters_txt_dir}'."
				echo "         Please make sure you have the following permissions:"

				if [[ ! -w "$parameters_txt_dir" ]]; then
					echo "         * Writing permissions"
				fi
				if [[ ! -r "$parameters_txt_dir" ]]; then
					echo "         * Reading permissions"
				fi
				exit 1
			fi

		else
			echo "Error >> CURATE got an invalid directory path '${parameters_txt_dir}' for 'parameters.txt'."
			echo "         Please make sure that your directory path is valid - and then try again."
			exit 1
		fi

	fi

	## Setup "Contamination References" (-cr)
	if [[ "$1" == "-cr" ]]; then
		if [[ "$cr_setup_dir" != "[None]" && "$cr_setup_dir" != "[Not set]" && -d "$cr_setup_dir" ]]; then
			echo "CURATE >> Contamination references are already set!"
			echo "          References directory: '$cr_setup_dir'"
			echo ""
			read -r -p "Would you like to set it up again? (Y/N): " cr_setup_prompt_0
		elif [[ "$cr_setup_dir" == "[Not set]" ]]; then
			echo "CURATE >> Contamination references setup for CURATE's Preprocessing was previously skipped."
			read -r -p "Would you like to set it up? (Y/N): " cr_setup_prompt_0	
		elif [[ "$cr_setup_dir" == "[None]" ]]; then
			cr_setup_prompt_0="Y"
		fi

		if [[ "$cr_setup_prompt_0" == "Y" ]]; then
			echo "--------------------------- Set up Contamination References? (Optional) ---------------------------"
			echo "To achieve better Preprocessed outputs, CURATE highly recommends setting up 'UniVec' and 'PhiX174'"
			echo "as contamination sequence references. This procedure is automatic and will consist of three steps:"
			echo " (1) Choose a directory where the sequence references (Prompt)"
			echo "       >> Contamination references directory is: '$cr_setup_dir'"
			echo " (2) Download the sequence files to that chosen directory"
			echo " (3) Index the sequences with Bowtie2"
			echo ""
			echo "This set up procedure is optional and can always be set up later if you choose to."
			echo "Here's how it can be done in either way:"
			echo " >> ./CURATE_${CURATE_version} -cr"
			echo " >> 'cr_setup_dir' parameter in 'parameters.txt'"
			echo ""
			echo "NOTE: If you skip this set up, CURATE won't be able to execute Bowtie2 as a preprocessing utility."
			echo "---------------------------------------------------------------------------------------------------"
			echo ""
			read -r -p "Would you like to proceed? (Y/N): " cr_setup_prompt_1
			
			if [[ "$cr_setup_prompt_1" == "Y" ]]; then

				cr_setup_prompt_2=""
				while [[ -z "$cr_setup_prompt_2" || ! -d "$cr_setup_prompt_2" || ! -w "$cr_setup_prompt_2" || ! -r "$cr_setup_prompt_2" ]]; do
				    read -r -e -p "Step 1/3 >> Where should CURATE store your contamination references? (Choose a directory): " cr_setup_prompt_2
				    
				    if [[ -z "$cr_setup_prompt_2" ]]; then
				    	echo "Setup Error >> You didn't provide any directory path - please try again."
				    elif [[ ! -d "$cr_setup_prompt_2" ]]; then
				        echo "Setup Error >> '$cr_setup_prompt_2' is not a valid directory. Please make sure it exists and then try again."
				    elif [[ ! -w "$cr_setup_prompt_2" || ! -r "$cr_setup_prompt_2" ]]; then

				    	cr_setup_prompt_2=$(realpath "$cr_setup_prompt_2")

					    if [[ ! -w "$cr_setup_prompt_2" ]]; then
					        echo "Setup Error >> Seems like you lack writing permissions at '$cr_setup_prompt_2'"
					    	echo ""
					    fi

					    if [[ ! -r "$cr_setup_prompt_2" ]]; then
					        echo "Setup Error >> Seems like you lack reading permissions at '$cr_setup_prompt_2'"
					    fi
					    echo "Please make sure they are granted to you first and then try again."
					fi
				done

				cr_setup_prompt_2=$(realpath "$cr_setup_prompt_2")

				echo "Step 2/3 >> Downloading the sequence files of 'UniVec' and 'PhiX174'..."
				mkdir -p "${cr_setup_prompt_2}/UniVec" "${cr_setup_prompt_2}/PhiX174"

				echo "* Downloading 'UniVec' FASTA file from 'https://ftp.ncbi.nlm.nih.gov/pub/UniVec/UniVec' ..."
				wget -O "${cr_setup_prompt_2}/UniVec/UniVec.fasta" "https://ftp.ncbi.nlm.nih.gov/pub/UniVec/UniVec"

				echo "* Downloading 'PhiX174' (Escherichia phage phiX174) ('NC_001422.1') FASTA file with Entrez-Direct ..."
				echo "  Source: 'https://www.ncbi.nlm.nih.gov/nuccore/NC_001422.1?report=fasta'"

				curl -L -s "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi?db=nucleotide&id=NC_001422.1&rettype=fasta&retmode=text&tool=CURATE${NCBI_API_PARAMETER}"

				echo "Step 2/3 >> Done!"

				chmod --reference="$0" "${cr_setup_prompt_2}/UniVec/UniVec.fasta"
				chmod --reference="$0" "${cr_setup_prompt_2}/PhiX174/PhiX174.fasta"

				echo "Step 3/3 >> The sequence files will now be indexed with Bowtie2 ..."

				sleep 1

				bowtie2-build "${cr_setup_prompt_2}/UniVec/UniVec.fasta" "${cr_setup_prompt_2}/UniVec/UniVec"
				bowtie2-build "${cr_setup_prompt_2}/PhiX174/PhiX174.fasta" "${cr_setup_prompt_2}/PhiX174/PhiX174"

				echo "Step 3/3 >> Done!"

				sed -i "s|cr_setup_dir=\".*\"|cr_setup_dir=\"$cr_setup_prompt_2\"|" "$parameters_txt"

			elif [[ "$cr_setup_dir" == "[None]" ]]; then
				sed -i "s|cr_setup_dir=\".*\"|cr_setup_dir=\"[Not set]\"|" "$parameters_txt"
				echo "CURATE >> You have skipped the setup for the contamination references."
			else
				echo "CURATE >> Setup was cancelled."
			fi
		else
			echo "CURATE >> Setup was cancelled."
		fi
	fi
}

Create_parameters_txt_file() {

	cat <<EOF > "$parameters_txt"
################# CURATE Default Parameters #################
#     Classification of Unmapped Reads, Attribution and     #
#           Transcriptome-based genome Expansion            #
#############################################################

### Version: ${CURATE_version} ###
### License: MIT

# GitHub Repository: 
# https://github.com/ILYAKAZHDAN/CURATE

# Here, you can customize the default (optional) parameters to optimize CURATE's runs.
# * We recommend customizing 'Optional Parameters' and 'Advanced Parameters' only.
# * However, 'Developer Settings' should NOT be modified at all - unless you are an advanced user.
#   (Modify these settings under your own risk.)

# -----------------------------------------------------------

### == Optional Parameters == ###

# STAR Indexing and Alignment #
default_x="[None]"
default_X="[None]"
default_H="2:4:16"
default_s="0.1:0.1,999:999,0.81:0.81,20:20,0.66:0.66"

# Outputs Processing #
default_O="T:F:T:F:T:T"

## == Advanced Parameters (Optional) == ##

# Outputs Processing #
default_T="T:T:F:T:T:T"

# Preprocessing #
default_p="FastP=None,Trimmomatic=5:20,MinLength=20,Bowtie2-UniVec=/lcrb/Ilya/CURATE_MScPipeline/Contamination_references/UniVec/UniVec,Bowtie2-PhiX174=/lcrb/Ilya/CURATE_MScPipeline/Contamination_references/PhiX174/PhiX174,3p_Repeats=10,LowComplexity-PolyG=GGGGG$,LowComplexity-SlidingG=(G{1,}.{0,1}G{4,}|G{2,}.{0,1}G{3,}|G{3,}.{0,1}G{2,}|G{4,}.{0,1}G{1,})$,LowComplexity-SlidingC=(C{1,}.{0,1}C{4,}|C{2,}.{0,1}C{3,}|C{3,}.{0,1}C{2,}|C{4,}.{0,1}C{1,})$,N_Content=5"
default_P="T:F:T"

cr_setup_dir="[None]"
# ^^ This is the set-up directory where the Contamination Sequences are stored.
#    If set to '[None]', you will be prompted to complete the setup by CURATE.
#    Replace with '[Not set]' to skip this setup.

rules_of_suspected_sources="CPA=A,R,tail,9,7,2;CPA_rc=T,F,tail,9,7,2"
# ^^ This is the set of rules that allows CURATE to detect suspected biological sources after preprocessing (in Primary STAR Align).
#    Replace with '[None]' to disable this analysis. This analysis will work only if Preprocessing is enabled.

# Overrepresented Sequences Classification and Reads Attribution #
default_F=2
# ^^ Specifies the last reachable State number

default_b="\
blastn -query [temp_query] -db nt -remote -entrez_query "Homo sapiens[organism]" -outfmt [output_format] -max_hsps 1 -max_target_seqs 5 -dust yes | sort -k1.10n -k3,3nr -k4,4nr -k12,12nr >> [temp_output]:\
blastn -query [temp_query] -db nt -remote -outfmt [output_format] -max_hsps 1 -max_target_seqs 5 -dust yes | sort -k1.10n -k3,3nr -k4,4nr -k12,12nr >> [temp_output]:\
blastx -query [temp_query] -db refseq_protein -remote -outfmt [output_format] -max_hsps 1 -max_target_seqs 5 -seg yes | sort -k1.10n -k3,3nr -k4,4nr -k12,12nr >> [temp_output]\
"
# ^^ Specifies the BLAST commands in a State-dependent manner - each command is assigned as an instruction to a subsequent State.
#    By default, States 0, 1 and 2 run BLASTn (Organism-specific reference), BLASTn (All references) and BLAST (All references), respectively.
#    Per-state details:
#    * State 0 (BLASTn) aligns the query against nucleotide collection (nt) database,  

default_q="15:10:10"
default_A="100:100,100-100:100-95,100-100:100-95"
default_d=75

# NCBI_API_KEY="[YOUR NCBI API KEY]"
# ^^ The E-utils API key increases the requests limit to 10 requests/sec (from 3 requests/sec without an API key.) 
#    To increase your limit, uncomment "NCBI_API_KEY="[YOUR NCBI API KEY]", and replace '[YOUR NCBI API KEY]' 
#    with your API key. You can create your own API key in NCBI's account settings, under "API Key Management":
#    https://account.ncbi.nlm.nih.gov/settings/
#
#    * NOTE: Using an API key is optional, since CURATE automatically adjusts the minimum requests rate. 
#      However, it is a recommended practice for most users who are likely to have large hit sequences
#      and would like to ensure a stable user-server traffic.

### == Developer Settings == ###

# Inputs debugging #
debug_inputs=true 
# ^^ Keep it 'true' to print debugging logs of the inputs that the user provides

## The following parameters below must not be changed (unless you are a developer!) 

# Base Utilities for the Preprocessing Function #
default_preprocessing_base_utilities=("FastP" "Trimmomatic" "SeqTrim" "MinLength" "Bowtie2" "3p_Repeats" "LowComplexity" "N_Content")
# ^^ Keep it unchanged, unless you add an explicit preprocessing utility.

# BLAST Table Hits Format and Columns #
output_format='6 qaccver saccver pident qcovs length mismatch gapopen qstart qend sstart send slen evalue bitscore ssciname stitle'
# ^^ This is the BLAST hits format, it must NOT be changed!!

# This setting sets the maximum allocated percentage of RAM that is allocated to STAR
# By default, it's set to 95% to allow STAR to use the majority of RAM, but not reach the limit.
STAR_Index_RAM_limit_percent=95

# ------------ The configuration file ends here! ------------
EOF

}

Get_Help() {
	echo "

 ########################### CURATE ##########################
 #     Classification of Unmapped Reads, Attribution and     #
 #           Transcriptome-based genome Expansion            #
 #############################################################

 Version: ${CURATE_version}
 GitHub Repository: https://github.com/ILYAKAZHDAN/CURATE

 Example command:
 ./CURATE_${CURATE_version} -i [FASTQ file(s) / dir] -f [Reference_Genome.fasta] -g [Reference_Genome.gff3] -o [outputs dir]

 == General ==
 -h/-help       Get help
 -v/-version    Get CURATE's current version
 -cr            Set up contamination references for Preprocessing
 -update        Checks for CURATE updates and downloads them
 -set_par [dir] Updates the location of 'parameters.txt'
 -par           Verifies the setup status of 'parameters.txt' and its location
 -c/-consensus  Runs Consensus Processing on multiple CURATE-analyzed samples
                syntax: '[Input samples dir] [Output dir]'
                expects: Input and Output directories

 == Required Parameters ==

 -i [1]  Path to input FASTQ(s)
         expects: Directory / file(s) containing FASTQs - with extensions - '.fastq', '.fq' or '.fastq.gz' (str)
 -f [2]  Genome sequence file (origin) of the organism of interest
         expects: '.fasta' or '.fa' (str)
 -g [3]  Genome annotation file (origin) of the organism of interest
         expects: '.gff3' (Note: '.gtf' annotation files are not supported by CURATE) (str)
 -o [4]  Output directory of the sample-specific, consensus results, and logs (str)

 == Optional Parameters ==

 STAR Indexing and Alignment:
 -x [5]  Path to the *Import* directory of the indexed origin genome (for Primary STAR)
         syntax: '[Path]' (str)
         default: '$default_x'
 -X [6]  Path to the *Export* directory of the indexed origin genome (for Primary STAR)
         syntax: '[Path]' (str)
         default: '$default_X'	
 -H [7]  Computational resources allocated for STAR and samtools
         syntax: '[#1]:[#2]:[#3]' (str)
           #1 = Number of threads for STAR Genome Indexing (int)
           #2 = Number of threads for STAR Align and samtools (int)
           #3 = Max allocated RAM (for STAR Genome Indexing)
         default: '$default_H'	
 -s [8]  Primary & Consecutive STAR Align mapping parameters (See README.md)
         syntax: '[#1]:[#1],[#2]:[#2],[#3]:[#3],[#4]:[#4],[#5]:[#5]' (str)
         default: '$default_s'	

 Outputs Processing:
 -O [9] Specifies output of Genome sequences, annotations, FASTQs, reports, and logs (See README.md)
         syntax: '[#1]:[#2]:[#3]:[#4]:[#5]:[#6]:[#7]:[#8]:[#9]:[#10]' (str) (T = True, F = False)
         default: '$default_O' 

 == Advanced Parameters (Optional) ==

 Outputs Processing:
 -T [10] Specifies output of temporary files (See README.md)
         syntax: '[#1]:[#2]:[#3]:[#4]:[#5]' (str) 
         default: '$default_T' 

 Preprocessing:
 -p [11] Preprocessing procedure of 'Unmapped.out.mate1' (after Primary STAR) (See README.md)
         syntax: '[#1],[#2],[#3],...[#N]' (str)
         default: '$default_p' 
 -P [12] Specifies output of the Preprocessing procedure (after Primary STAR)
         syntax: '[#1],[#2],[#3]' (str)
           #1 = Delete all Preprocessed intermediate files >> 'T' or 'F' (T = True, F = False) 
           #2 = Produce FastQC reports >> 'T' or 'F' (T = True, F = False) 
           #3 = Produce Final Preprocessed FASTQ to final outputs >> 'T' or 'F' (T = True, F = False)
         default: '$default_P'

 Overrepresented Sequences Classification and Reads Attribution:
 -F [13] Last (Final) State
         syntax: '[Number of Final State]' (int) 
         default: '$default_F'
 -b [14] BLAST Commands (per State) (See README.md)
         syntax: '[#1]:[#2]:[#3]:...[#N]' (str)
         default: '$default_b'
 -q [15] Query batch sizes (per State) (See README.md)
         syntax: '[#1]:[#2]:[#3]:...[#N]' (str)
         default: '$default_q'
 -A [16] Multiple attempts of hits filtering in BLAST by Identity (%) and Query Coverage (%) (per State) (See README.md)
         syntax: '[#1],[#2],[#3],...[#N]' (str)
         default: '$default_A' 
 -d [17] Minimum overlap between derivatives and longest representatives for reads attribution
         syntax: '[Overlap proportion]' (float)
         default: '$default_d'
"
}

Get_DefaultInputs() {

	## Whitelist all parameters that CURATE can accept
	allowed_param_whitelist=(
		"default_x" "default_X" "default_H" "default_s" "default_O" "default_T" "default_p"
		"default_P" "default_F" "default_b" "default_q" "default_A" "default_d" "cr_setup_dir" "rules_of_suspected_sources"
		"debug_inputs" "default_preprocessing_base_utilities" "output_format" "STAR_Index_RAM_limit_percent" "NCBI_API_KEY" "hit_categories"
	)

	allowed_param_whitelist_pattern=$(IFS='|'; echo "${allowed_param_whitelist[*]}")

	allowed_patterns='^[[:space:]]*#|^$|^[[:space:]]*('"$allowed_param_whitelist_pattern"')=.*$'

	## Check for errors in the configuration file
	# If there is a syntax error:
	if ! bash -n "$parameters_txt" 2>/dev/null; then
	    echo "Error >> There might be a syntax error that relates to one of the parameters in 'parameters.txt'."
		echo "         Please fix this - and then try running CURATE again."
		exit 1
	# Otherwise, if the user mentioned a non-existent parameter in the whitelist:
	elif grep -qE -v "$allowed_patterns" "$parameters_txt"; then
		echo "Error >> 'parameters.txt' might have an invalid parameter or parameters that it cannot accept."
		echo "         Please fix this - and then try running CURATE again."
		exit 1
	fi

	# Source the configuration file (to load & apply the variables in the job session)
	. "$parameters_txt"

	# Check if there's any missing parameters and add the missing ones to the list
	# If it's 'NCBI_API_KEY' - do not consider it as a missing parameter (because it's optional.)
	
	missing_default_parameters=()
	for allowed_param in "${allowed_param_whitelist[@]}"; do
		if [[ -z "${!allowed_param}" && "$allowed_param" != "NCBI_API_KEY" ]]; then
			missing_default_parameters+=("$allowed_param")
		elif [[ ! -z "${!allowed_param}" && "$allowed_param" == "NCBI_API_KEY" ]]; then
			export NCBI_API_KEY
		fi
	done

	NCBI_API_PARAMETER=""
	E_utils_delay_between_requests=3
	if [[ -n "${NCBI_API_KEY+set}" ]]; then
		if [[ -n "$NCBI_API_KEY" && "$NCBI_API_KEY" != "[YOUR NCBI API KEY]" ]]; then
			NCBI_API_PARAMETER="&api_key=$NCBI_API_KEY"
			E_utils_delay_between_requests=0.5
			echo "CURATE >> Successfully loaded your NCBI API key! Requests rate will be increased."
		else
		   	echo "CURATE >> CURATE tried loading your NCBI API key but it's empty. Please check 'parameters.txt' and then try again."
		fi
	else
		echo "CURATE >> CURATE will run without an NCBI API key! Requests rate will be limited."
	fi

	# If there is at least one missing parameter, report it to the user - and then:
	# 1) Create the configuration file from scratch (with the built-in defaults)
	# 2) Source it to load the variables to the shell
	if [[ "${#missing_default_parameters[@]}" -gt 0 ]]; then
		echo "* Configuration file 'parameters.txt' has ${#missing_default_parameters[@]} missing/unset default parameter(s)!"
		echo "  Here's the list of all misconfigured parameter(s):"
		for missing_param in "${missing_default_parameters[@]}"; do
			echo "  * '$missing_param'"
		done
		echo "  Therefore, CURATE will reset the configuration file to its built-in defaults and re-load it!"

		# Create the config file from scratch
		Create_parameters_txt_file

		# Source the configuration file (to load & apply the variables in the job session)
		. "$parameters_txt"
	fi

	echo "* Successfully loaded the configuration file 'parameters.txt' - ${#allowed_param_whitelist[@]} default parameters for CURATE are set!"

	# for allowed_param in "${allowed_param_whitelist[@]}"; do
	# 	echo "'${allowed_param}' >>> ${!allowed_param}"
	# done

	## Validate the input for "rules_of_suspected_sources":

	rulenames_of_suspected_sources_array=()

	if [[ "$rules_of_suspected_sources" != "[None]" ]]; then
		per_rule_regex="^[a-zA-Z0-9_]+=[ACGTNU],[FR],(tail|region),[0-9]+,[0-9]+,[0-9]+$"

		IFS=';' read -ra rules_of_suspected_sources_array <<< "$rules_of_suspected_sources"

		pass_rules_formatting=true

		if [[ "${#rules_of_suspected_sources_array[@]}" -gt 0 ]]; then
			
			# If there is at least one rule, add "Unknown" as an expected source
			rulenames_of_suspected_sources_array+=("Unknown")

			for rule in "${rules_of_suspected_sources_array[@]}"; do
				if [[ ! "$rule" =~ $per_rule_regex ]]; then
					pass_rules_formatting=false
					echo "Error >> Default parameter 'rules_of_suspected_sources' got an invalid rule '$rule'."
				else
					rulename="${rule%%=*}"
					rulenames_of_suspected_sources_array+=("$rulename")
				fi
			done
		else
			pass_rules_formatting=false
			echo "Error >> Default parameter 'rules_of_suspected_sources' doesn't have any value."
		fi

		if [[ "$pass_rules_formatting" == false ]]; then
			issues_to_address=$((issues_to_address + 1))
			echo "It expects this formatting per rule:"
			echo "[Rule name]=[Query base],[Search direction],[Search type],[Min total bases],[Min consecutive bases],[Max mismatches];<Additional rules...>"
		fi

	fi


}

Get_UserInputs() {
	# If the first argument is "h" or "help", execute the Get_Help function
	if [[ "$1" == "-h" || "$1" == "-help" ]]; then
		Get_Help
		exit 0

	# Else if 1st argument is "v" or "version"
	elif [[ "$1" == "-v" || "$1" == "-version" ]]; then
		echo "CURATE >> You are currently running CURATE ${CURATE_version}."
		exit 0

	# Else if 1st argument is "update"
	elif [[ "$1" == "-update" ]]; then
		Update_CURATE "$1"
		exit 0

	# Else if 1st argument is "cr"
	elif [[ "$1" == "-cr" ]]; then
		Setup "$1"
		exit 0

	# Else if 1st argument is "c" or "consensus"
	elif [[ "$1" == "-c" || "$1" == "-consensus" ]]; then
		if [[ -n "$2" && -n "$3" ]]; then
			if [[ -d "$2" && -d "$3" ]]; then
				if [[ -r "$2" && -w "$3" ]]; then
					Consensus_Processing "$2" "$3"
					exit 0
				else
					if [[ ! -r "$2" ]]; then
						echo "CURATE >> Seems like you lack sufficient reading permissions at '$2'. CURATE needs them to read the sample directories."
						echo "          You may need to ask your administrator or the owner to grant those permissions to you - it should resolve the problem."
					fi

					if [[ ! -r "$3" ]]; then
						echo "CURATE >> Seems like you lack sufficient writing permissions at '$3'. CURATE needs them to read the sample directories."
						echo "          You may need to ask your administrator or the owner to grant those permissions to you - it should resolve the problem."
					fi
					exit 1
				fi
			else
				if [[ ! -d "$2" ]]; then
					echo "CURATE >> Your input path '$2' is not an existing directory. Please provide a valid directory."
				fi

				if [[ ! -d "$3" ]]; then
					echo "CURATE >> Your output path '$3' is not an existing directory. Please provide a valid directory."
				fi
				echo "          Use: 'curate -c [Input samples dir] [Output dir]'"
				exit 1
			fi

		else
			if [[ ! -n "$2" ]]; then
				echo "CURATE >> You didn't enter any input directory path."
			fi

			if [[ ! -n "$3" ]]; then
				echo "CURATE >> You didn't enter any output directory path."
			fi

			echo "          Please use: 'curate -c [Input samples dir] [Output dir]'"
			exit 1
		fi

	# Else if 1st argument is "param"
	elif [[ "$1" == "-par" ]]; then
		if [[ "$parameters_txt_dir" == "[None]" || "$parameters_txt_dir" == "" ]]; then
			echo "CURATE >> The directory of 'parameters.txt' is not set!"
			echo "          Please complete the set-up process and then try running again."
		else
			echo "CURATE >> Configuration file's setup is already done!"
			echo "          * Directory is set: '${parameters_txt_dir}'"
			if [[ -f "$parameters_txt" ]]; then
				echo "          * 'parameters.txt' is set!"
			else
				echo "          * 'parameters.txt' is NOT set! (Please verify manually that it exists.)"
			fi
		fi
		exit 1

	elif [[ "$1" == "-set_par" ]]; then
		Setup "$1" "$2"
		exit 0

	elif [[ "${#1}" -gt 2 ]]; then
		echo "CURATE >> The parameter '$1' is invalid. Please specify one that exists or see help by typing '-h'."
		exit 1

	# Else if - the user didn't mention any arguments at all
	elif [[ "$*" == "" ]]; then
		echo "CURATE >> Welcome! You are currently running CURATE ${CURATE_version}."
		echo "          Use '-h' or '-help' to get started."
		exit 0
	fi

	# Create an empty list which will collect the parameters that the user provides
	input_parameters=()

	# Define 'getopts' that accepts the parameters and their arguments (as mentioned above)
	while getopts ":i:f:g:o:x:X:H:s:T:O:p:P:F:b:q:A:d:" args; do

		case "$args" in
			i) i="$OPTARG" ;;
			f) f="$OPTARG" ;;
			g) g="$OPTARG" ;;
			o) o="$OPTARG" ;;
			x) x="$OPTARG" ;;
			X) X="$OPTARG" ;;
			H) H="$OPTARG" ;;
			s) s="$OPTARG" ;;
			T) T="$OPTARG" ;;
			O) O="$OPTARG" ;;
			p) p="$OPTARG" ;;
			P) P="$OPTARG" ;;
			F) F="$OPTARG" ;;
			b) b="$OPTARG" ;;
			q) q="$OPTARG" ;;
			A) A="$OPTARG" ;;
			d) d="$OPTARG" ;;

			# Handle errors involving missing arguments 
			:)	echo "CURATE >> The parameter '-$OPTARG' requires an argument. Please specify it."; exit 1 ;;
			
			# Handle errors involving invalid options (parameters)
			\?)	echo "CURATE >> The parameter '-$OPTARG' is invalid. Please specify one that exists or see help by typing '-h'."; exit 1 ;;
		esac

		# Add each parameter to the list of input parameters
		input_parameters+=("$args")

	done

	# Addition error handling of the required parameters:

	# input_params=("$@")
	# echo "Order of the parameters:"
	# echo "${input_params[@]}"

	# This array retrieves all of the parameters that were provided, in the exact order as an array
	# e.g., (i f g t o)
	#input_parameters=( $(printf "%s\n" "$@" | grep '^-.' | cut -c 2-) )

	# echo "PROVIDED INPUT:"
	# echo "${input_parameters[*]}"

	required_parameters=("i" "f" "g" "o")
	issues_to_address=0

	# Check if any required parameter is missing (unspecified)
	for required_parameter in "${required_parameters[@]}"; do
		required_param_specified=false
		for input_parameter  in "${input_parameters[@]}"; do
			if [[ "$required_parameter" == "$input_parameter" ]]; then
				required_param_specified=true
				break
			fi
		done

		if [[ "$required_param_specified" == false ]]; then
			echo "CURATE >> You have neither specified the required parameter '-${required_parameter}', nor its argument. Please provide both of them."
			issues_to_address=$((issues_to_address + 1))
		fi
	done

	# If the parameter doesn't have any assigned value OR is wrongly parsed (like "parameter1 = -parameter2")
	for input_parameter in "${input_parameters[@]}"; do
		# echo "Iterating over; $input_parameter"
		if [[ -z "${!input_parameter}" || "${!input_parameter}" == -* && "$input_parameter" != "s" && "$input_parameter" != "i" ]]; then
			echo "CURATE >> The parameter '-$input_parameter' requires a valid argument. Please specify and verify it."
			issues_to_address=$((issues_to_address + 1))
		fi
	done

	### STOP-SIGN CHECKPOINT
	if [[ "$issues_to_address" -gt 0 ]]; then
		echo "*** Please address ${issues_to_address} issue(s) involving one or more parameters (as mentioned above ^^) before proceeding."
		exit 1
	fi


	#### ========================
	#### PART 2: Parse the inputs
	#### ========================
	# The second part of this function validates, interprets and processes the inputs of the user
	# so that CURATE could streamline them into its workflow and variables that it uses

	shopt -s nullglob
	issues_to_address=0

	### ===================================================================
	### Required parameters:
	### In this section, the input of the parameters is compulsory.
	### If not provided, the pipeline won't let the user to run it.
	### For these parameters, there are NO defaults - and the user MUST specify all of them.
	### ===================================================================

	### Required parameters:
	
	# ===== Required parameters ===== #

	# ==================================================
	# (1) "-i" >> Path to input FASTQs
	# ==================================================
	# Ensure that FASTQs input directory/file(s) exist

	fastq_inputs=()

	# Types of supported inputs:
	# - Specific file(s) and wildcard patterns 
	# - Directory
	# *** Supported extensions (.fastq / .fq / .mate1 / .mate2 / .fastq.gz / .fq.gz / .mate1.gz / .mate2.gz)

	# If the user specifies a directory:
	if [[ -d "$i" ]]; then
		fastq_input_type=1
		# echo "Option #1 executed - detected directory"
		# Check for recursive permissions at the directory provided by the user
		if [[ -r "$i" && -z "$(find "$i" ! -readable -print -quit)" ]]; then
			fastq_inputs=( "$i"/*.fastq "$i"/*.fq "$i"/*.mate1 "$i"/*.mate2 "$i"/*.fastq.gz "$i"/*.fq.gz "$i"/*.mate1.gz "$i"/*.mate2.gz )
			for fastq_i in "${!fastq_inputs[@]}"; do
				fastq=$(basename "${fastq_inputs[$fastq_i]}")
				fastq_inputs["$fastq_i"]="$fastq"
			done

		else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> Seems like you lack sufficient recursive reading permissions at '$i'."
			echo "          CURATE needs them to read the input directory - all files in that directory must be readable."
			echo "          Please ask your administrator to grant those permissions to you - and then try again."	
		fi

	# Otherwise, if the user specifies a file / pattern of files (w/ wildcards):
	else
		# echo "Option #2 executed - detected file / pattern with wildcards"
		# Retrieves an array list containing an expansion of all files in the path mentioned
		# Using "shopt -s nullglob", Bash expands all files in the path, and saves them into an array
		fastq_input_type=2
		candidate_fastq_inputs=( $i )
		set_original_fastqs_path=$(dirname "$i")
		if [[ -d "$set_original_fastqs_path" ]]; then
			for file in "${candidate_fastq_inputs[@]}"; do
				# Extract the fastq file name
				fastq=$(basename "$file")

				if [[ "$fastq" == *.fastq || "$fastq" == *.fq || "$fastq" == *.mate1 || "$fastq" == *.mate2 || "$fastq" == *.fastq.gz || "$fastq" == *.fq.gz || "$fastq" == *.mate1.gz || "$fastq" == *.mate2.gz ]]; then
					# Check that the user has permissions to read the fastq file
					if [[ -r "$file" ]]; then	

						# If the file is non-compressed
						if [[ "$fastq" == *.fastq || "$fastq" == *.fq || "$fastq" == *.mate1 || "$fastq" == *.mate2 ]]; then
							fastq_inputs+=("$fastq")
						# Otherwise - if the file is compressed
						else
							# If the original FASTQs input directory grants writing permissions for the user 
							if [[ -w "$set_original_fastqs_path" ]]; then
								fastq_inputs+=("$fastq")

							# Otherwise - without writing permissions, CURATE cannot proceed.
							else
								issues_to_address=$((issues_to_address + 1))
								echo "CURATE >> Seems like you lack sufficient writing permissions at '$set_original_fastqs_path'."
								echo "          CURATE needs them to write the temporary FASTQ input files outputs after de-compressing '$fastq'."
								echo "          Please ask your administrator or the owner to grant those permissions to you - and then try again."						
							fi
						fi
					else
						issues_to_address=$((issues_to_address + 1))
						echo "CURATE >> Seems like you lack sufficient reading permissions for '$fastq'."
						echo "          CURATE needs them to read this file. Please ask your administrator to grant those permissions to you - and then try again."	
					fi
				else
					issues_to_address=$((issues_to_address + 1))
					echo "CURATE >> '$fastq' is not a valid FASTQ file. Please double-check that its extension matches to one of the following:"
					echo "          '.fastq' or '.fq' or '.mate1' or '.mate2' or '.fastq.gz' or '.fq.gz' or '.mate1.gz' or '.mate2.gz'"
				fi
			done
		fi
	fi

	if [[ "${#fastq_inputs[@]}" -eq 0 ]]; then
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> The parameter '-i' requires an existing directory containing FASTQs or FASTQ file(s)."
		echo "          Your input '$i' matches neither. Please try correcting the input(s) and then try again."
	fi

	if [[ "$issues_to_address" -eq 0 ]]; then
		i=$(realpath "$i")
		if [[ "$fastq_input_type" -eq 1 ]]; then
			# If the FASTQ input type is a directory, take it.
			set_original_fastqs_path="$i"
		else
			# If the FASTQ inputs type is a specific FASTQ or multiple file FASTQ-pattern, take the directory name.
			set_original_fastqs_path=$(dirname "$i")
		fi
	fi

	# ==================================================
	# (2) "-f" >> Genome sequences file (origin) of the organism of interest
	# ==================================================
	# Ensure that the FASTA Input is given (the path to the FASTA sequences genome file)
	# & that the user has reading permissions

	if [[ ! -f "$f" ]]; then
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> The parameter '-f' requires a valid FASTA (sequences) file. Please try again and specify an existing file."
	elif [[ ! "$f" == *.fa && ! "$f" == *.fasta ]]; then
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> The parameter '-f' requires a FASTA (sequences) file with a valid extension - '.fasta' or '.fa'. Please try again and specify a FASTA file."
	elif [[ ! -r "$f" ]]; then
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> Seems like you lack sufficient reading permissions at '$f'. CURATE needs them to read the input FASTA sequence file."
		echo "          You may need to ask your administrator or the owner to grant those permissions to you - it should resolve the problem."
	fi

	# 2) Process "-f" and "-g":
	# Assign "-f" input to the FASTA input directory and file name by stripping:
	if [[ "$issues_to_address" -eq 0 ]]; then
		f=$(realpath "$f")
		fasta_input=$(basename "$f")
		set_original_genome_fasta_path=$(dirname "$f")
	fi

	# ==================================================
	# (3) "-g" >> Genome annotations file (origin) of the organism of interest
	# ==================================================
	# Ensure that the GFF3 Input is given (the path to the GFF3 annoations genome file)
	# & that the user has reading permissions
	
	if [[ ! -f "$g" ]]; then
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> The parameter '-g' requires a valid GFF3 (annotations) file. Please try again and specify an existing file."
	elif [[ ! "$g" == *.gff3 ]]; then
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> The parameter '-g' requires a GFF3 (annotations) file with a valid extension - '.gff3'. Please try again and specify a GFF3 file."
	elif [[ ! -r "$g" ]]; then
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> Seems like you lack sufficient reading permissions at '$g'. CURATE needs them to read the input GFF3 annotation file."
		echo "          You may need to ask your administrator or the owner to grant those permissions to you - it should resolve the problem."
	fi

	# (3) Assign "-g" input to the GFF3 input directory and file name by stripping:
	if [[ "$issues_to_address" -eq 0 ]]; then
		g=$(realpath "$g")
		gff3_input=$(basename "$g")
		set_original_genome_gff3_path=$(dirname "$g")
	fi

	### Formerly known as TaxID (-t) argument, now retired (because it's not *directly* used by CURATE):
	# # ==================================================
	# # "-t" >> Scientific name or TaxID of the organism of interest
	# # ==================================================

	# ==================================================
	# (4) "-o" >> Outputs directory of the sample-specific, consensus results, and logs
	# ==================================================
	# (4) Ensure that the output directory exists (the path to the FASTQs)
	#     & that the user has writing permissions inside the directory

	if [[ ! -d "$o" ]]; then
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> The parameter '-o' requires a valid directory path to the outputs. Please try again and specify an existing path."
	elif [[ ! -w "$o" || ! -r "$o" ]]; then
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> CURATE has insufficient permissions at the outputs directory that you mentioned:"
		echo "          Output directory: '$o'"
		echo "          It needs the following permission(s) to access this directory correctly:"

		if [[ ! -w "$o" ]]; then
			echo "          * Writing permissions"
		fi

		if [[ ! -r "$o" ]]; then
			echo "          * Reading permissions"
		fi

		echo "          Please ask your administrator or the owner to grant them to you - and then try again."
	fi

	# 4) Process "-o":
	if [[ "$issues_to_address" -eq 0 ]]; then
		o=$(realpath "$o")
		sample_root_path="$o"

	fi

	### ===================================================================
	### Optional parameters:
	### In this section, the input of the parameters is completely optional.
	### However, they are validated - if provided.
	### When not provided, the pipeline will use the defaults.
	### ===================================================================

	# Call "Get_DefaultInputs" to get the default parameters from "parameters.txt"
	if [[ "$issues_to_address" -eq 0 ]]; then
		Get_DefaultInputs
	fi

	# ===== Optional parameters ===== #

	# ==================================================
	# (5) "-x" >> Path to the import directory of the indexed origin genome (for Primary STAR)
	# ==================================================

	# Check that the default variable is defined
	if [[ -v default_x ]]; then

		# If the user didn't provided an input - retrieve it from the default parameter.
		if [[ ! -v x ]]; then
			x="$default_x"
		fi

		if [[ "$x" != "[None]" ]]; then

			# (6) Ensure that the STAR Indexing Input is given (the path to the STAR indexing directory exists),
			#     & that the user has reading permissions
			if [[ ! -d "$x" ]]; then
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The parameter '-x' requires a valid directory path to import existing STAR indexed-genome files."
				echo "          Please try again and specify an existing path."
			elif [[ ! -w "$x" || ! -r "$x" ]]; then
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> Seems like you lack sufficient reading and/or writing permissions at '$x'."
				echo "          CURATE needs them to write and read the STAR Indexing inputs."
				echo "          You may need to ask your administrator or the owner to grant those permissions to you."
			fi

			req_star_index_files=("Genome" "SA" "SAindex" "chrLength.txt" "chrName.txt" "chrNameLength.txt" "chrStart.txt" "genomeParameters.txt")
			missing_star_index_files=()

			for file in "${req_star_index_files[@]}"; do
				if [[ ! -f "$x/$file" ]]; then
					missing_star_index_files+=("$file")
				fi
			done

			if [[ "${#missing_star_index_files[@]}" -gt 0 ]]; then
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The import directory ('-X') at '$x' doesn't have all the required STAR indexing files for the parameter '-x'."
				echo "          Please add the missing file(s) to that directory or choose another directory that contains all necessary indexed genome files."
				echo "          Here's what's missing:"
				for file in "${missing_star_index_files[@]}"; do
					echo "          - $file"
				done
				
			elif [[ "$issues_to_address" -eq 0 ]]; then
				import_primary_indexed_genome_dir=$(realpath "$x")
			fi

		# If the Primary genome indexing path is set to '[None]' - 
		# it lets CURATE know that it should re-generate the genome indexing files from scratch.
		else
			import_primary_indexed_genome_dir="$x"
		fi

	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-x' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	# ==================================================
	# (6) "-X" >> Path to the export directory of the indexed origin genome (for Primary STAR)
	# ==================================================

	if [[ -v default_X ]]; then
		if [[ ! -v X ]]; then
			X="$default_X"
		fi

		# If the export directory is set:
		if [[ "$X" != "[None]" ]]; then

			if [[ ! -d "$X" ]]; then
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The parameter '-X' requires a valid directory path where the STAR-indexed origin genome"
				echo "          files will be automatically exported to. Please try again and specify an existing path."
			elif [[ ! -w "$X" || ! -r "$X" ]]; then
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> Seems like you lack sufficient reading and/or writing permissions at '$X'."
				echo "          CURATE needs them to write and read the STAR Indexing inputs."
				echo "          You may need to ask your administrator or the owner to grant those permissions to you."
			
			# If the import directory is set as well:
			elif [[ "$x" != "[None]" ]]; then
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> CURATE got both importing ('-x') and exporting ('-X') directory paths - and they are in conflict."
				echo "          Both parameters cannot be used at the same time; you can only use one of them in a given run:"
				echo "          >> Use '-x' if you would like to import indexed files from: '$x'"
				echo "          >> Use '-X' if you would like to export indexed files to:   '$X'"
			fi

			req_star_index_files=("Genome" "SA" "SAindex" "chrLength.txt" "chrName.txt" "chrNameLength.txt" "chrStart.txt" "genomeParameters.txt")
			existing_star_index_files=()

			for file in "${req_star_index_files[@]}"; do
				if [[ -f "$X/$file" ]]; then
					existing_star_index_files+=("$file")
				fi
			done

			if [[ "${#existing_star_index_files[@]}" -gt 0 ]]; then
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The export directory ('-X') at '$X' already has ${#existing_star_index_files[@]} existing STAR-indexed file(s)."
				echo "          To prevent overwriting - please ensure that the export directory is completely empty."
				echo "          Here's what's in there:"
				for file in "${existing_star_index_files[@]}"; do
					echo "          - $file"
				done
			fi

			if [[ "$issues_to_address" -eq 0 ]]; then
				export_primary_indexed_genome_dir=$(realpath "$X")
			fi
		else
			export_primary_indexed_genome_dir="$X"
		fi

	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-X' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	# ==================================================
	# (7) "-H" >> Number of threads that STAR will use for Genome Indexing and Alignment
	# ==================================================
	# If the number of threads for STAR indexing and alignment are given:
	
	# Check that the default variable is defined
	if [[ -v default_H ]]; then

		# If the user didn't provided an input - retrieve it from the default parameter.
		if [[ ! -v H ]]; then
			H="$default_H"
		fi

		# (7) Ensure that the input is given properly
		IFS=':' read -r -a H_input <<< "$H"
		if [[ "${#H_input[@]}" -eq 3 ]]; then
			pos_int_regex="^[1-9][0-9]*$"
			if [[ "${H_input[0]}" =~ $pos_int_regex && "${H_input[1]}" =~ $pos_int_regex && "${H_input[2]}" =~ $pos_int_regex ]]; then
				STAR_Index_runThreadN="${H_input[0]}"
				STAR_Align_runThreadN="${H_input[1]}"
				STAR_Index_max_RAM_GB="${H_input[2]}"
			else
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The processing power parameters were not specified correctly."
				echo "          They should be provided as positive integers, and separated by one colon, as follows:"
				echo "          '[Indexing threads]:[Alignment threads]:[Max RAM (GB)]'"
			fi
		else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> The processing power parameters were not specified correctly."
			echo "          They should be provided as positive integers, and separated by one colon, as follows:"
			echo "          '[STAR Indexing threads]:[STAR Alignment/samtools threads]:[Max RAM (GB)]'"
		fi
	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-H' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	# ==================================================
	# (8) "-s" >> STAR Align mapping parameters using values
	# ==================================================
	# If the STAR Align parameters are given:

	IFS=',' read -r -a s_input_default <<< "$default_s"

	IFS=':' read -r -a s_0_def <<< "${s_input_default[0]}"
	IFS=':' read -r -a s_1_def <<< "${s_input_default[1]}"
	IFS=':' read -r -a s_2_def <<< "${s_input_default[2]}"
	IFS=':' read -r -a s_3_def <<< "${s_input_default[3]}"
	IFS=':' read -r -a s_4_def <<< "${s_input_default[4]}"

	# Check that the default variable is defined
	if [[ -v default_s ]]; then

		# If the user didn't provided an input - retrieve it from the default parameter.
		if [[ ! -v s ]]; then
			s="$default_s"
		fi

		# Ensure that the input is given properly
		IFS=',' read -r -a s_input <<< "$s"
		if [[ "${#s_input[@]}" -eq 5 ]]; then

			IFS=':' read -r -a s_0 <<< "${s_input[0]}"
			IFS=':' read -r -a s_1 <<< "${s_input[1]}"
			IFS=':' read -r -a s_2 <<< "${s_input[2]}"
			IFS=':' read -r -a s_3 <<< "${s_input[3]}"
			IFS=':' read -r -a s_4 <<< "${s_input[4]}"

			if [[ "${#s_0[@]}" -eq 2 && "${#s_1[@]}" -eq 2 && "${#s_2[@]}" -eq 2 && "${#s_3[@]}" -eq 2 && "${#s_4[@]}" -eq 2 ]]; then

				float_regex="^(0(\.[0-9]+)?|1(\.0+)?)$"
				pos_int_regex="^[1-9][0-9]*$"
				STAR_outFilterMismatchNoverLmax=()

				# STAR Parameter #1: outFilterMismatchNoverLmax:
				if [[ ${s_0[0]} =~ $float_regex || "${s_0[0]}" == "-" ]] && [[ ${s_0[1]} =~ $float_regex || "${s_0[1]}" == "-"  ]]; then
					STAR_outFilterMismatchNoverLmax=("${s_0[@]}")

					if [[ "${s_0[0]}" == "-" ]]; then
						STAR_outFilterMismatchNoverLmax[0]="${s_0_def[0]}"
					fi

					if [[ "${s_0[1]}" == "-" ]]; then
						STAR_outFilterMismatchNoverLmax[1]="${s_0_def[1]}"
					fi

				else
					issues_to_address=$((issues_to_address + 1))
					echo "CURATE >> STAR Parameter #1 'outFilterMismatchNoverLmax' requires two float values (within 0 to 1), separated by colon ':', or you could use the defaults by specifying a dash '-'."
					echo "          Instead, your input is: '${s_0[0]}:${s_0[1]}', and it doesn't satisfy these requirements. Please try adjusting it, and then try again."
				fi

				# STAR Parameter #2: outFilterMultimapNmax
				if [[ ${s_1[0]} =~ $pos_int_regex || "${s_1[0]}" == "-" ]] && [[ ${s_1[1]} =~ $pos_int_regex || "${s_1[1]}" == "-"  ]]; then
					STAR_outFilterMultimapNmax=("${s_1[@]}")

					if [[ "${s_1[0]}" == "-" ]]; then
						STAR_outFilterMultimapNmax[0]="${s_1_def[0]}"
					fi

					if [[ "${s_1[1]}" == "-" ]]; then
						STAR_outFilterMultimapNmax[1]="${s_1_def[1]}"
					fi

				else
					issues_to_address=$((issues_to_address + 1))
					echo "CURATE >> STAR Parameter #2 'outFilterMultimapNmax' requires two positive integer values (>0), separated by colon ':', or you could use the defaults by specifying a dash '-'."
					echo "          Instead, your input is: '${s_1[0]}:${s_1[1]}', and it doesn't satisfy these requirements. Please try adjusting it, and then try again."
				fi

				# STAR Parameter #3: outFilterMatchNminOverLread
				if [[ ${s_2[0]} =~ $float_regex || "${s_2[0]}" == "-" ]] && [[ ${s_2[1]} =~ $float_regex || "${s_2[1]}" == "-"  ]]; then
					STAR_outFilterMatchNminOverLread=("${s_2[@]}")

					if [[ "${s_2[0]}" == "-" ]]; then
						STAR_outFilterMatchNminOverLread[0]="${s_2_def[0]}"
					fi

					if [[ "${s_2[1]}" == "-" ]]; then
						STAR_outFilterMatchNminOverLread[1]="${s_2_def[1]}"
					fi

				else
					issues_to_address=$((issues_to_address + 1))
					echo "CURATE >> STAR Parameter #3 'outFilterMatchNminOverLread' requires two float values (within 0 to 1), separated by colon ':', or you could use the defaults by specifying a dash '-'."
					echo "          Instead, your input is: '${s_2[0]}:${s_2[1]}', and it doesn't satisfy these requirements. Please try adjusting it, and then try again."
				fi

				# STAR Parameter #4: outFilterMatchNmin
				if [[ ${s_3[0]} =~ $pos_int_regex || "${s_3[0]}" == "-" ]] && [[ ${s_3[1]} =~ $pos_int_regex || "${s_3[1]}" == "-"  ]]; then
					STAR_outFilterMatchNmin=("${s_3[@]}")

					if [[ "${s_3[0]}" == "-" ]]; then
						STAR_outFilterMatchNmin[0]="${s_3_def[0]}"
					fi

					if [[ "${s_3[1]}" == "-" ]]; then
						STAR_outFilterMatchNmin[1]="${s_3_def[1]}"
					fi

				else
					issues_to_address=$((issues_to_address + 1))
					echo "CURATE >> STAR Parameter #4 'outFilterMatchNmin' requires two positive integer values (>0), separated by colon ':', or you could use the defaults by specifying a dash '-'."
					echo "          Instead, your input is: '${s_3[0]}:${s_3[1]}', and it doesn't satisfy these requirements. Please try adjusting it, and then try again."
				fi

				# STAR Parameter #5: outFilterScoreMinOverLread
				if [[ ${s_4[0]} =~ $float_regex || "${s_4[0]}" == "-" ]] && [[ ${s_4[1]} =~ $float_regex || "${s_4[1]}" == "-"  ]]; then
					STAR_outFilterScoreMinOverLread=("${s_4[@]}")

					if [[ "${s_4[0]}" == "-" ]]; then
						STAR_outFilterScoreMinOverLread[0]="${s_4_def[0]}"
					fi

					if [[ "${s_4[1]}" == "-" ]]; then
						STAR_outFilterScoreMinOverLread[1]="${s_4_def[1]}"
					fi

				else
					issues_to_address=$((issues_to_address + 1))
					echo "CURATE >> STAR Parameter #5 'outFilterScoreMinOverLread' requires two float values (within 0 to 1), separated by colon ':', or you could use the defaults by specifying a dash '-'."
					echo "          Instead, your input is: '${s_4[0]}:${s_4[1]}', and it doesn't satisfy these requirements. Please try adjusting it, and then try again."
				fi

			else
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The STAR align parameters weren't filled correctly for the '-s' parameter."
				echo "          The input expects five STAR align parameters (separated by a comma ',') with only two values - Primary - P, Consecutive - C (separated by a colon ':') as follows:"
				echo "          #1                                              #2                                    #3                                                #4                              #5"
				echo "          '[MismatchNoverLmax - P]:[MismatchNoverLmax - C],[multimapNmax - P]:[multimapNmax - C],[MatchNminOverLread - P]:[MatchNminOverLread - C],[MatchNmin - P]:[MatchNmin - C],[ScoreMinOverLread - P]:[ScoreMinOverLread - C]"

			fi

		else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> The STAR align parameters weren't specified correctly in the '-s' parameter."
			echo "          The input expects five STAR align parameters (separated by a comma ',') with only two values - Primary - P, Consecutive - C (separated by a colon ':') as follows:"
			echo "          #1                                              #2                                    #3                                                #4                              #5"
			echo "          '[MismatchNoverLmax - P]:[MismatchNoverLmax - C],[multimapNmax - P]:[multimapNmax - C],[MatchNminOverLread - P]:[MatchNminOverLread - C],[MatchNmin - P]:[MatchNmin - C],[ScoreMinOverLread - P]:[ScoreMinOverLread - C]"
		fi

	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-s' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	########## Outputs processing ##########

	# ==================================================
	# (9) "-O" >> Specifies which output files will be created using flags 
	# ==================================================
	# Specifies which outputs will be created

	# Check that the default variable is defined
	if [[ -v default_O ]]; then

		# If the user didn't provided an input - retrieve it from the default parameter.
		if [[ ! -v O ]]; then
			O="$default_O"
		fi

		# (7) Ensure that the input is given properly
		O_replaced="$O"
		O_replaced="${O_replaced//T/true}"
		O_replaced="${O_replaced//F/false}"
		IFS=':' read -r -a O_input <<< "$O_replaced"
		if [[ "${#O_input[@]}" -eq 6 ]]; then
			O_vals_validated=0
			for O_val in "${O_input[@]}"; do
				if [[ "$O_val" == true || "$O_val" == false ]]; then
					O_vals_validated=$((O_vals_validated + 1))
				fi
			done

			if [[ "$O_vals_validated" -eq 6 ]]; then

				# Reject the assignments if:
				# If S. Additions is False and S. Final is True   --> Reject the assignments
				# If S. Additions is False and C. Final is True   --> Reject the assignments

				# Else: Accept the assignments

				if [[ "${O_input[0]}" == false && "${O_input[1]}" == true ]] || [[ "${O_input[0]}" == false && "${O_input[3]}" == true ]]; then
					issues_to_address=$((issues_to_address + 1))
					echo "CURATE >> The parameter '-O' got a combination of flags that CURATE won't be able to handle."
					echo "          Instead of using '$O', please try adjusting the flags to one of five combinations below:"
					echo "          1) [Sample Genome Additions] (T) AND [Sample Genome Final] (T)"
					echo "          2) [Sample Genome Additions] (T) AND [Consensus Genome Additions] (T)"
					echo "          3) [Sample Genome Additions] (T) AND [Consensus Genome Final] (T)"
					echo "          4) [Sample Genome Additions] (F) AND [Sample Genome Final] (F)"
					echo "          5) [Sample Genome Additions] (F) AND [Consensus Genome Final] (F)"
				else
					conflicts_with_c=0
					if [[ "${O_input[2]}" == true && "$enable_consensus_processing" == false ]]; then
						conflicts_with_c=$((conflicts_with_c + 1))
						echo "CURATE >> The parameter '-O' got 'T' (True) for producing Consensus Genome Additions."
						echo "          However, it conflicts with the parameter '-C', which has Consensus Processing disabled."
						echo "          Please enable the Consensus Processing by setting 'T' (True) in the parameter '-C'."
					fi
					if [[ "${O_input[3]}" == true && "$enable_consensus_processing" == false ]]; then
						conflicts_with_c=$((conflicts_with_c + 1))
						echo "CURATE >> The parameter '-O' got 'T' (True) for producing Consensus Genome Additions."
						echo "          However, it conflicts with the parameter '-C', which has Consensus Processing disabled."
						echo "          Please enable the Consensus Processing by setting 'T' (True) in the parameter '-C'."
					fi

					if [[ "$conflicts_with_c" -eq 0 ]]; then
						produce_sample_specific_genome_contigs="${O_input[0]}"
						produce_sample_specific_final_genome="${O_input[1]}"
						produce_consensus_genome_additions="${O_input[2]}"
						produce_consensus_final_genome="${O_input[3]}"
						produce_mapped_reads_fastq="${O_input[4]}"
						produce_unmapped_reads_fastq="${O_input[5]}"
					fi

				fi
			else
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The flags for the parameter '-O' weren't specified correctly."
				echo "          It expects 6 flags (either 'T' - True or 'F' - False), separated by colons ':', as shown in the following format:"
				echo "            #1                #2              #3                          #4                        #5             #6"
				echo "          '[Contigs Genomes]:[Final Genomes]:[Contigs Genomes CONSENSUS]:[Final Genomes CONSENSUS]:[Mapped.fastq]:[Unmapped_reads.fastq]:'"
			fi
		else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> The flags for the parameter '-O' weren't specified correctly."
			echo "          It expects 6 flags (either 'T' - True or 'F' - False), separated by colons ':', as shown in the following format:"
			echo "            #1                #2              #3                          #4                        #5             #6"
			echo "          '[Contigs Genomes]:[Final Genomes]:[Consensus Genome Additions]:[Consensus Genome Final]:[Mapped.fastq]:[Unmapped_reads.fastq]:'"
		fi

	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-O' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	# ===== Advanced parameters (Optional) ===== #

	########## Outputs processing ##########

	# ==================================================
	# (10) "-T" >> Specifies which temporary files will be created using flags
	# ==================================================
	# Specifies which temporary files will be created

	# Check that the default variable is defined
	if [[ -v default_T ]]; then

		# If the user didn't provided an input - retrieve it from the default parameter.
		if [[ ! -v T ]]; then
			T="$default_T"
		fi

		# (7) Ensure that the input is given properly
		T_replaced="$T"
		T_replaced="${T_replaced//T/true}"
		T_replaced="${T_replaced//F/false}"
		IFS=':' read -r -a T_input <<< "$T_replaced"
		if [[ "${#T_input[@]}" -eq 6 ]]; then
			T_vals_validated=0
			for T_val in "${T_input[@]}"; do
				if [[ "$T_val" == true || "$T_val" == false ]]; then
					T_vals_validated=$((T_vals_validated + 1))
				fi
			done

			if [[ "$T_vals_validated" -eq 6 ]]; then

				cleanup_temp_files_types=()
				cleanup_temp_files_paths=()

				if [[ "${T_input[0]}" == true ]]; then
					cleanup_temp_files_types+=("Input FASTQ")
					cleanup_temp_files_paths+=("raw_data/Unmapped.out.mate1")
				fi

				if [[ "${T_input[1]}" == true ]]; then
					cleanup_temp_files_types+=("Output FASTQ")
					cleanup_temp_files_paths+=("STAR_Align/Unmapped.out.mate1 STAR_Align/Mapped.fastq")
				fi

				if [[ "${T_input[2]}" == true ]]; then
					cleanup_temp_files_types+=("Input Genome")
					cleanup_temp_files_paths+=("Genome/")
				fi

				if [[ "${T_input[3]}" == true ]]; then
					cleanup_temp_files_types+=("Output BAM")
					cleanup_temp_files_paths+=("STAR_Align/Aligned.sortedByCoord.out.bam")
				fi

				if [[ "${T_input[4]}" == true ]]; then
					cleanup_temp_files_types+=("Input BLAST Query")
					cleanup_temp_files_paths+=("Unmapped_seqs/temp_query")
				fi

				if [[ "${T_input[5]}" == true ]]; then
					cleanup_temp_files_types+=("Output BLAST")
					cleanup_temp_files_paths+=("Unmapped_seqs/temp_blast")
				fi

			else
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The flags for the parameter '-T' weren't specified correctly."
				echo "          It expects 6 flags (either 'T' - True or 'F' - False), separated by colons ':', as shown in the following format:"
				echo "          '[Temp Input FASTQ]:[Temp Output FASTQ]:[Temp Genome]:[Temp .BAM]:[Temp query]:[Temp .BLAST]'"
			fi
		else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> The flags for the parameter '-T' weren't specified correctly."
			echo "          It expects 6 flags (either 'T' - True or 'F' - False), separated by colons ':', as shown in the following format:"
			echo "          '[Temp Input FASTQ]:[Temp Output FASTQ]:[Temp Genome]:[Temp .BAM]:[Temp query]:[Temp .BLAST]'"
		fi

	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-T' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	########## Preprocessing ##########

	# ==================================================
	# (11) "-p" >> Preprocessing procedure of 'Unmapped.out.mate1' (in Primary STAR)
	# ==================================================

	# Check that the default variable is defined
	if [[ -v default_p ]]; then

		# If the user didn't provided an input - retrieve it from the default parameter.
		if [[ ! -v p ]]; then
			p="$default_p"
		fi

		#IFS=',' read -r -a p_input <<< "$p"
		if [[ "${#p}" -gt 0 || "$p" != "[None]" ]]; then
			missing_utilities=()

			# Mapfile function ensures that each utility key-value pair is correctly split by ",".
			# It is a crucial function that handles also a complex user input (e.g., LowComplexity-related regex patterns)
			# This is how it works:
			# 1) preprocessing_input is taken as input
			# 2) perl function looks for two patterns ("lookahead") at the same time:
			#    - Any character that is not part of a regex ('=' or ',')
			#    - An equal sign ('=') that follows that parameter
			# 3) Once a match is found, it will split the key-value pair by "," before the next parameter
			
			mapfile -t utility_keys_values < <(echo "$p" | perl -pe 's/,(?=[^=,]+=)/\n/g')

			for key_value_pair in "${utility_keys_values[@]}"; do
				utility_key="${key_value_pair%%=*}"

			#for p_val in "${p_input[@]}"; do
				utility_exists=false
				for base_p_val in "${default_preprocessing_base_utilities[@]}"; do
					if [[ "$utility_key" == *"$base_p_val"* ]]; then
						utility_exists=true
						break
					fi
				done

				if [[ "$utility_exists" == false ]]; then
					missing_utilities+=("$utility_key")
				fi
			done

			if [[ "${#missing_utilities[@]}" -eq 0 ]]; then
				#procedure_utilities_regex="^[^=,]+=[^,]+(,[^=,]+=[^,]+)*$"
				#procedure_utilities_regex="^[^[:space:]=,]+=[^[:space:],]+(,[^[:space:]=,]+=[^[:space:],]+)*$"
				procedure_utilities_regex="^([^[:space:]=,]+=[^[:space:]=]+)(,[^[:space:]=,]+=[^[:space:]=]+)*$"

				float_regex="^[+-]?[0-9]*\.?[0-9]+$"

				if [[ "$p" =~ $procedure_utilities_regex ]]; then
					
					pass_p_procedure=true

					for key_value_pair in "${utility_keys_values[@]}"; do
						key="${key_value_pair%%=*}"
						value="${key_value_pair#*=}"
						IFS=':' read -ra sub_values <<< "$value"

						if [[ "$key" == "Trimmomatic" ]]; then
							req_sub_values_count=2
						else
							req_sub_values_count=1
						fi

						# Check the number of subvalues (based on the ":" separator)
						if [[ ! "${#sub_values[@]}" -eq 2 && "$key" == "Trimmomatic" ]]; then
							pass_p_procedure=false
							issues_to_address=$((issues_to_address + 1))
							echo "CURATE >> For the parameter '-p', the 'Trimmomatic' utility requires 2 (numeric) values: [Sliding window]:[Quality]."
							echo "          Instead, you entered ${#sub_values[@]} value(s) - please resolve this before proceeding."
						elif [[ ! "${#sub_values[@]}" -eq 1 && ! "$key" == "Trimmomatic" ]]; then
							pass_p_procedure=false
							issues_to_address=$((issues_to_address + 1))
							echo "CURATE >> For the parameter '-p', the '$key' utility requires only a single (numeric) value."
							echo "          Instead, you entered ${#sub_values[@]} value(s) - please resolve this before proceeding."
						fi
						
						if [[ "$key" == "Trimmomatic" || "$key" == "MinLength" || "$key" == "3p_Repeats" || "$key" == "N_Content" ]]; then
							numeric_sub_values=0
							for sub_value in "${sub_values[@]}"; do
								if [[ "$sub_value" =~ $float_regex ]]; then
									numeric_sub_values=$((numeric_sub_values + 1))
								fi
							done

							if [[ "$numeric_sub_values" -lt "$req_sub_values_count" ]]; then
								pass_p_procedure=false
								issues_to_address=$((issues_to_address + 1))
								echo "CURATE >> For the parameter '-p', the '$key' utlity requires all $req_sub_values_count value(s) to be numeric."
								echo "          Instead, you provided $numeric_sub_values numeric value(s). Please resolve this and then try again."
							fi

						fi

						if [[ "$key" == *"LowComplexity"* && ! "$key" =~ ^LowComplexity-.+ ]]; then
							pass_p_procedure=false
							issues_to_address=$((issues_to_address + 1))
							echo "CURATE >> For the parameter '-p', you didn't provide any identifier name for 'LowComplexity'."
							echo "          The identifier name allows the pipeline to distinguish Low Complexity patterns and regions from one another."
							echo "          Please provide it in this format: 'LowComplexity-[Identifier name]=[Low Complexity Pattern]'"
						fi

						# key="Bowtie2-UniVec"
						# value="/lcrb/Ilya/CURATE_MScPipeline/Contamination_references/UniVec/UniVec"

						if [[ "$key" == *"Bowtie2"* ]]; then
							# Ensures that the Bowtie2 was written correctly
							if [[ "$key" =~ ^Bowtie2-.+ ]]; then

								contamination_seqs_dir=$(dirname "$value")
								abundant_seqs_prefix=$(basename "$value")
								contamination_seqs_files=( "$contamination_seqs_dir/$abundant_seqs_prefix"* )

								# echo "${contamination_seqs_files[@]}"

								# If there are no matches
								if [[ "${#contamination_seqs_files[@]}" -eq 0 ]]; then
									pass_p_procedure=false
									issues_to_address=$((issues_to_address + 1))
								    echo "CURATE >> For the parameter '-p', there are no files that matched the prefix '$value'."
								    echo "          Please provide a correct prefix basename for the indexed files, and then try again."
								
								# If there is a single match, but it is a directory
								elif [[ "${#contamination_seqs_files[@]}" -eq 1 && -d "${contamination_seqs_files[0]}" ]]; then
								    pass_p_procedure=false
									issues_to_address=$((issues_to_address + 1))
								    echo "CURATE >> For the parameter '-p', '$value' appears to be a directory, not a path that contains a prefix."
								    echo "          Please provide the latter and then try again."
								elif [[ ! -r "$contamination_seqs_dir" ]]; then
									pass_p_procedure=false
									issues_to_address=$((issues_to_address + 1))
									echo "CURATE >> For the parameter '-p', it seems that you lack reading permissions for the directory:"
									echo "          '$contamination_seqs_dir'"
									echo "          Please make sure these permissions are granted to you - and then try again."
								fi

							# Otherwise, return an error
							else
								pass_p_procedure=false
								issues_to_address=$((issues_to_address + 1))
								echo "CURATE >> For the parameter '-p', you didn't provide any identifier name for Bowtie2."
								echo "          The identifier name allows the pipeline to distinguish Abundant Sequences from one another."
								echo "          Please provide it in this format: 'Bowtie2-[Identifier name]=[Directory of AbundantSeq-indexed files]'"
							fi
						fi

						if [[ "$key" == *"SeqTrim"* ]]; then 
							if [[ ! "$key" =~ ^SeqTrim-.+ ]]; then
								pass_p_procedure=false
								issues_to_address=$((issues_to_address + 1))
								echo "CURATE >> For the parameter '-p', you didn't provide any min length for 'SeqTrim'."
								echo "          This sets the min length threshold for keeping reads after trimming."
								echo "          Please provide it in this format: 'SeqTrim-[Min length]=[adapters.fasta]'"
							elif [[ ! -f "$value" ]]; then
								pass_p_procedure=false
								issues_to_address=$((issues_to_address + 1))
								echo "CURATE >> For the parameter '-p', you provided an invalid path for 'SeqTrim':"
								echo "          '$value'"
								echo "          Please make sure that the adapters file exists, and then try again."
							elif [[ ! -r "$value" ]]; then
								pass_p_procedure=false
								issues_to_address=$((issues_to_address + 1))
								echo "CURATE >> For the parameter '-p', it seems that you lack reading permissions for reading the adapters file for 'SeqTrim':"
								echo "          '$value'"
								echo "          Please make sure these permissions are granted to you - and then try again."
							fi
						fi

					done

					if [[ "$pass_p_procedure" == true ]]; then
						primary_unmapped_procedure="$p"
					fi

				else
					issues_to_address=$((issues_to_address + 1))
					echo "CURATE >> The preprocessing values for the parameter '-p' seem to be wrongly written!"
					echo "          Please check the syntax, and make sure that every utility in the preprocessing procedure:"
					echo "          - Is followed by an equal sign '='"
				    echo "          - Is assigned with at least one value"
					echo "          - Is separated by commas ','"
					echo "          - Contains no spaces"
					echo "          It should follow this formatting: 'Parameter1=Value1,Parameter2=Value2,Parameter3=Value3,...'"
				fi

			else
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The parameter '-p' requires mentioning only existing preprocessing utilities."
				echo "          However, you provided ${#missing_utilities[@]} missing utilities:"
				for missing_utility in "${missing_utilities[@]}"; do
					echo "          - $missing_utility"
				done
				echo "         ^^ Such utility/utilties couldn't be found in the default preprocessing procedure!"
				echo "            Only the following default utilities (and their derivatives) can be accepted as input:"
				for base_p_val in "${default_preprocessing_base_utilities[@]}"; do
					echo "            - $base_p_val"
				done
				echo ""
			fi

		# If no preprocessing utilities were mentioned '[None]' - it lets CURATE know that it should skip this step.
		elif [[ "$p" == "[None]" ]]; then
			primary_unmapped_procedure="$p"

		else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> The parameter '-p' requires the preprocessing steps to be separated by commas ','."
			echo "          It should follow this format: 'Trimmomatic=...,MinLength=..., etc."
		fi
	
	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-p' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	# ==================================================
	# (12) "-P" >> Create FastQC reports while preprocessing 'Unmapped.out.mate1' (in Primary STAR)
	# ==================================================  

	# Check that the default variable is defined
	if [[ -v default_P ]]; then

		# If the user didn't provided an input - retrieve it from the default parameter.
		if [[ ! -v P ]]; then
			P="$default_P"
		fi

		P_replaced="$P"
		P_replaced="${P_replaced//T/true}"
		P_replaced="${P_replaced//F/false}"
		IFS=':' read -r -a P_input <<< "$P_replaced"
		if [[ "${#P_input[@]}" -eq 3 ]]; then
			P_vals_validated=0
			for P_val in "${P_input[@]}"; do
				if [[ "$P_val" == true || "$P_val" == false ]]; then
					P_vals_validated=$((P_vals_validated + 1))
				fi
			done

			if [[ "$P_vals_validated" -eq 3 ]]; then
				preprocessing_delete_intermediates="${P_input[0]}"
				preprocessing_fastQC_reports="${P_input[1]}"
				preprocessing_processed_output="${P_input[2]}"
			else
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The flags for the parameter '-P' weren't specified correctly."
				echo "          It expects three flags (either 'T' - True or 'F' - False), separated by colons ':', as shown in the following format:"
				echo "          '[Delete intermediates]:[FastQC reports]:[Output Processed FASTQ]'"
			fi
			
		else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> The flags for the parameter '-P' weren't specified correctly."
			echo "          It expects three flags (either 'T' - True or 'F' - False), separated by colons ':', as shown in the following format:"
			echo "          '[Delete intermediates]:[FastQC reports]:[Output Processed FASTQ]'"
		fi

	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-P' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	########## BLAST and States ##########

	# ==================================================
	# (13) "-F" >> Last (Final) State
	# ==================================================
	# Specifies the last state

	# Check that the default variable is defined
	if [[ -v default_F ]]; then

		# If the user didn't provided an input - retrieve it from the default parameter.
		if [[ ! -v F ]]; then
			F="$default_F"
		fi

		pos_int_regex="^[1-9][0-9]*$"
		if [[ $F =~ $pos_int_regex ]]; then
			final_state="$F"
		else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> The parameter '-F' requries the Final State to be a positive integer (>0). Please adjust it and then try again."
		fi

	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-F' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	# ==================================================
	# (14) "-b" >> BLAST commands (blastn ...: blastx) (BLAST command per State)
	# ==================================================

	unset blast_commands_dict
	unset state_taxid_references
	unset state_organism_references
	unset state_organism_references_underscore
	declare -g -A blast_commands_dict
	declare -g -A state_taxid_references
	declare -g -A state_organism_references
	declare -g -A state_organism_references_underscore

	# Check that the default variable is defined
	if [[ -v default_b ]]; then

		# If the user didn't provided an input - retrieve it from the default parameter.
		if [[ ! -v b ]]; then
			b="$default_b"
		fi

		# Separate the blast commands by ":" (colons) to an array
		IFS=':' read -r -a b_input <<< "$b"

		# If the length of the array (number of BLAST commands) matches to the number of states.
		if [[ "${#b_input[@]}" -eq $((final_state + 1)) ]]; then
			
			b_val_i=0
			blast_commands_validated=0

			for b_val in "${b_input[@]}"; do

				read -ra conv_cmd_array <<< "$b_val" 
				blast_type="${conv_cmd_array[0]}" #This command extracts the first part of the command, revealing the type of BLAST

				if [[ "$blast_type" == "blastn" || "$blast_type" == "blastx" || "$blast_type" == "tblastx" ]]; then
					if [[ "$b_val_i" -eq 0 && "$b_val" == *"blast"* && "$b_val" == *"-query [temp_query]"* && "$b_val" == *'-entrez_query "'*'"'* && "$b_val" == *"-outfmt [output_format]"* && "$b_val" == *"[temp_output]"* ]]; then
						blast_commands_dict["$b_val_i"]="$b_val"
						blast_commands_validated=$((blast_commands_validated + 1))
					elif [[ "$b_val_i" -gt 0 && "$b_val" == *"blast"* && "$b_val" == *"-query [temp_query]"* && "$b_val" == *"-outfmt [output_format]"* && "$b_val" == *"[temp_output]"* ]]; then
						blast_commands_dict["$b_val_i"]="$b_val"
						blast_commands_validated=$((blast_commands_validated + 1))
					else
						issues_to_address=$((issues_to_address + 1))
						echo "CURATE >> The BLAST command you provided for State #${b_val_i} in the parameter '-b' was not correctly filled."
					fi
					b_val_i=$((b_val_i + 1))
				fi

			done

			if [[ "$blast_commands_validated" -lt "${#b_input[@]}" ]]; then
				issues_to_address=$((issues_to_address + 1))
				echo "  ^^ Please make sure that each BLAST command you provide:"
				echo "     - Is either 'blastn', 'blastx' or 'tblastx'."
				echo "     - Contains the query parameter and its placeholder argument (for temporary input) '-query [temp_query]'"
				echo "     - Contains the output format parameter and its placeholder argument '-outfmt [output_format]'" 
				echo "     - Contains the output placeholder argument (for temporary output) '[temp_output]'"
				echo "     - Is separated by colons ':', as such: 'blastn...:blastx...:blastx...'"
				echo "     - An exception: State 0 must include a specific organism-related search parameter and placeholder '-entrez_query [organism]'"
				echo "     BLAST commands also need to be enclosed by double quotes."
			else

				## Validate the organism reference inputs given in the BLAST commands
				for (( iterable_state = 0; iterable_state <= final_state; iterable_state++ )); do
					input_cmd="${blast_commands_dict["$iterable_state"]}"

					#entrez_query_pattern='-entrez_query *"([^"]+)\[[oO][rR][gG]([nN]|[aA][nM][iI][sS][mM])\]"'

					# Here, we use a special pattern variable "entrex_query_pattern", which allows us to:
					# - Extract precisely only the organism scientific name / taxid 
					#   (based on the first capture group "<Organism/TaxID>[organism]...", before the opening "[" square bracket)
					# - Ignore all trailing text (including cell-lines identifiers and/or their pattern for
					#   cell-line exclusion, e.g., "NOT cell line[All Fields] NOT cell-line[All Fields]") 
					#   in the regex matching, while still passing the pattern to BLAST in the downstream command. 
					#   For this, we use "\].*", which matches the closing bracket of [ORGN] or [organism] and includes
					#   all text to the right - up until the final closing quote. 
					entrez_query_pattern='-entrez_query *"([^"\[]+)\[[oO][rR][gG]([nN]|[aA][nM][iI][sS][mM])\].*"'

					if [[ "$input_cmd" =~ $entrez_query_pattern ]]; then

						# Extract directly the organism name / taxid using
						# the first capture group (based on a regex expression match):
						extracted_match="${BASH_REMATCH[1]}" 

						# If the user has a match containing a TaxID
						if [[ "$extracted_match" == *"txid"* ]]; then
							taxid_reference=$(echo "$input_cmd" | grep -oP '(?<=txid)\d+')
							organism_reference=$(curl -s "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esummary.fcgi?db=taxonomy&id=${taxid_reference}&retmode=json&tool=CURATE${NCBI_API_PARAMETER}" | jq -r ".result[\"${taxid_reference}\"].scientificname")
							organism_reference_underscore="${organism_reference// /_}"

						# Otherwise, assume it's a scientific name
						else
							organism_reference="${extracted_match//_/ }"
							organism_reference_underscore="${extracted_match// /_}"
							organism_reference_term="${organism_reference// /+}"

							taxid_reference=$(curl -s "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esearch.fcgi?db=taxonomy&term=${organism_reference_term}&retmode=json&tool=CURATE${NCBI_API_PARAMETER}" | jq -r '.esearchresult.idlist[0]')

							input_cmd="${input_cmd//$extracted_match/$organism_reference}"
						fi

					# If the user omits a scientific name, then assume it's all organisms
					else
						taxid_reference="All"
						organism_reference="All"
						organism_reference_underscore="All"
					    # echo "* Search reference is set to ALL organisms"
					fi

					if [[ "$taxid_reference" == "null" || "$organism_reference" == "null" ]]; then
						issues_to_address=$((issues_to_address + 1))
						echo "CURATE >> For the parameter '-b', State #${iterable_state}'s BLAST command got an invalid TaxID or scientific name."
						echo "          Please specify a valid query (TaxID / scientific name) and then try again."
					else
						state_taxid_references["$iterable_state"]="$taxid_reference"
						state_organism_references["$iterable_state"]="$organism_reference"
						state_organism_references_underscore["$iterable_state"]="$organism_reference_underscore"
						blast_commands_dict["$iterable_state"]="$input_cmd"
					fi

				done
			fi

		else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> The parameter '-b' requires the number of BLAST commands (separated by colons ':') to match the number of states."
			echo "          In your case, the Final State is set to #${final_state} - and therefore, it expects $((final_state + 1)) commands."
			echo "          Instead, you provided ${#b_input[@]} value(s)."
			echo "          Please try again with this format: '[BLAST cmd1]:[BLAST cmd2]:[BLAST cmd3]:..."	
		fi

	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-b' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	# ==================================================
	# (15) "-q" >> Query batch sizes for each State that calls BLAST
	# ==================================================
	# Specifies the query batch sizes per state

	# Check that the default variable is defined
	if [[ -v default_q ]]; then

		# If the user didn't provided an input - retrieve it from the default parameter.
		if [[ ! -v q ]]; then
			q="$default_q"
		fi

		pos_int_regex="^[1-9][0-9]*$"
		IFS=':' read -r -a q_input <<< "$q"
		if [[ "${#q_input[@]}" -eq $((final_state + 1)) ]]; then
			q_vals_validated=0
			for q_val in "${q_input[@]}"; do
				if [[ $q_val =~ $pos_int_regex ]]; then
					q_vals_validated=$((q_vals_validated + 1))
				fi
			done

			if [[ "$q_vals_validated" -eq $((final_state + 1)) ]]; then
				query_batch_sizes=("${q_input[@]}")
			else
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The parameter '-q' requries all ${#q_input[@]} batch size values to be positive integers (>0)."
				echo "          Your input includes $((${#q_input[@]} - q_vals_validated)) value(s) that don't satisfy this requirement."
			fi
		else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> The parameter '-q' requires the number of batch size values to match the number of states."
			echo "          In your case, the Final State is set to #${final_state} - and therefore, it expects $((final_state + 1)) batch size values."
			echo "          Instead, you provided ${#q_input[@]} value(s)."	
		fi

	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-q' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	# ==================================================
	# (16) "-A" >> Multiple attempts of hits filtering in BLAST by Identity (%) and Query Coverage (%)
	# ==================================================

	# Check that the default variable is defined
	if [[ -v default_A ]]; then

		# If the user didn't provided an input - retrieve it from the default parameter.
		if [[ ! -v A ]]; then
			A="$default_A"
		fi

		IFS=',' read -r -a A_input <<< "$A"
		if [[ "${#A_input[@]}" -eq $((final_state + 1)) ]]; then
			missing_A_inputs=0
			for A_val in "${A_input[@]}"; do
				IFS=':' read -r -a A_subvalue <<< "$A_val"
				if [[ "${#A_subvalue[@]}" -ne 2 ]]; then
					missing_A_inputs=$((missing_A_inputs + 1))
				fi
			done

			if [[ "$missing_A_inputs" -eq 0 ]]; then
				i_A_val=0
				sub_subvalues_to_address=0
				for A_val in "${A_input[@]}"; do
					IFS=':' read -r -a A_subvalue <<< "$A_val"
					IFS='-' read -r -a A_sub_subvalue_0 <<< "${A_subvalue[0]}"
					IFS='-' read -r -a A_sub_subvalue_1 <<< "${A_subvalue[1]}"
					if [[ "${#A_sub_subvalue_0[@]}" != "${#A_sub_subvalue_1[@]}" ]]; then
						sub_subvalues_to_address=$((sub_subvalues_to_address + 1))
						issues_to_address=$((issues_to_address + 1))
						echo "CURATE >> The parameter '-A' requires the number of attempts for both Identity and Query Coverage to match."
						echo "          Currently, for State #${i_A_val}, the number of attempts are not equal! (${#A_sub_subvalue_0[@]} attempt(s) in Identity != ${#A_sub_subvalue_1[@]} attempt(s) in Query Coverage)"
						echo "          Please try resolving it by explicitly mentioning the attempts, separated by dashes '-'."
						echo "          Try using this format: '[Id1]-[Id2]-...:[Qc1]-[Qc2]-...,...'"
					fi
					i_A_val=$((i_A_val + 1))
				done

				if [[ "$sub_subvalues_to_address" -eq 0 ]]; then
					attempt_filters_per_state="$A"
				fi

			else
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The parameter '-A' requires mentioning the percentages both for Identity and for Query Coverage."
				echo "          Please try again with this format: '[Id]:[Qc],[Id]:[Qc],...'"
			fi

		else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> The parameter '-A' requires the number of filters (separated by commas ',') to match the number of states."
			echo "          In your case, the Final State is set to #${final_state} - and therefore, it expects $((final_state + 1)) filters."
			echo "          Instead, you provided ${#A_input[@]} value(s)."
			echo "          Please try again with this format: '[Id]:[Qc],[Id]:[Qc],...'"	
		fi
	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-A' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	# ==================================================
	# (17) "-d" >> Minimum overlap between derivatives and longest representatives for reads attribution
	# ==================================================

	# Check that the default variable is defined
	if [[ -v default_d ]]; then

		# If the user didn't provided an input - retrieve it from the default parameter.
		if [[ ! -v d ]]; then
			d="$default_d"
		fi

		# Check that the user has specified a valid percentage (integer within 0 to 100)
		int_regex="^([0-9]|[1-9][0-9]|100)$"
		if [[ $d =~ $int_regex ]]; then
			min_derivatives_overlap_per="$d"
		else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> The parameter '-d' requires a valid percentage (%) integer value in range (within 0 to 100.) Please specify one - and then try again."
		fi

	else
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The parameter '-d' doesn't have any assigned default value! Please check that the default parameter is specified correctly - and then try again."
	fi

	### PARAMETERS CONDITIONS END HERE ###

	### STOP-SIGN CHECKPOINT ###
	if [[ "$issues_to_address" -gt 0 ]]; then
		echo "*** Heads up! Please address ${issues_to_address} issue(s) involving one or more parameters (as mentioned above ^^) before proceeding."
		exit 1
	fi

	### INPUTS DEBUGGING ###
	if [[ "$debug_inputs" == true ]]; then

		echo "------------- CURATE Inputs Debugging is Enabled! -------------"
		echo ""
		echo "You provided the following inputs:"
		echo ""
		echo "****** Required parameters ******"
		echo "   User-input:"
		echo "[#1]  i = '$i'"
		echo " Directory to FASTQ files: '$set_original_fastqs_path'"
		echo " ${#fastq_inputs[@]} FASTQ file(s):"
		for fastq in "${fastq_inputs[@]}"; do
			echo " - ${fastq}"
		done
		echo "[#2]  f = '$f'"
		echo "[#3]  g = '$g'"
		# echo "[#4]  t = $t"
		# echo "	Main organism ref: $organism_reference_input"
		# echo "	Main organism ref (with underscore): $organism_reference_underscore_input"
		# echo "	TaxID ref: $taxid_reference_input"
		echo "[#4]  o = '$o'"
		echo ""
		echo "****** Optional parameters (Defaults) ******"
		echo "   User-input*:  Passed**:"
		echo "[#5]  x = $x >> '$import_primary_indexed_genome_dir' (Imported indexed files directory)" #5
		echo "[#6]  X = $X >> '$export_primary_indexed_genome_dir' (Exported indexed files directory)" #6
		echo "[#7]  H = $H >> $STAR_Index_runThreadN, $STAR_Align_runThreadN, $STAR_Index_max_RAM_GB" #7
		echo "[#8]  s = $s >> ${STAR_outFilterMismatchNoverLmax[*]}, ${STAR_outFilterMultimapNmax[*]}, ${STAR_outFilterMatchNminOverLread[*]}, ${STAR_outFilterMatchNmin[*]}, ${STAR_outFilterScoreMinOverLread[*]}" #8
		echo "[#9]  T = $T >> ${cleanup_temp_files_types[*]}" #9
		echo "[#10] O = $O >> $produce_sample_specific_genome_contigs, $produce_sample_specific_final_genome, $produce_consensus_genome_additions, $produce_consensus_final_genome" #10
		echo "[#11] p = $p" #11
		echo " >> " 
		echo "$primary_unmapped_procedure" #11
		echo "[#12] P = $P >> $preprocessing_delete_intermediates, $preprocessing_fastQC_reports, $preprocessing_processed_output" #12
		echo "[#13] F = $F >> $final_state" #13
		echo "[#14] b = $b >>" #14
		echo ""

		# Sorts the KEYS (States) in order - and shows the VALUES (BLAST commands) that follow them:
		for b_i in $(printf '%s\n' "${!blast_commands_dict[@]}" | sort -n); do
		    echo -e "State #${b_i}:"
		    echo -e "  Command: ${blast_commands_dict[$b_i]}"
		    echo -e "  Organism ref: '${state_organism_references[$b_i]}'"
		    echo -e "  Organism ref (underscore): '${state_organism_references_underscore[$b_i]}'"
		    echo -e "  Organism ref (TaxID): ${state_taxid_references[$b_i]}"
		done

		echo ""
		echo "[#15] q = $q >> ${query_batch_sizes[*]}" #15
		echo "[#16] A = $A >> $attempt_filters_per_state" #16
		echo "[#17] d = $d" #17
		echo ""
		echo "*  User-input is the raw input that user provides. Unprovided parameters will be shown as an empty string."
		echo "** Passed stands for the processed inputs that will be assigned as variables for CURATE. If ungiven by the user, CURATE will assign the defaults."
		echo "---------------------------------------------------------------"
		echo ""

	fi

	echo "CURATE >> Checking the integrity of the input files ... This process may take a few minutes."

	## Create "job_metadata.tsv" - a full report of the job status
	if [[ "${#fastq_inputs[@]}" -gt 1 ]]; then
		type_of_inputs="Multiple"
	else
		type_of_inputs="Single"
	fi

	# passed_parameters="${type_of_inputs}\t$(basename "$f")\t$(basename "$g")\t$(basename "$o")\t$(basename "$x")\t$(basename "$X")\t$H\t${STAR_Index_runThreadN}\t${STAR_Align_runThreadN}\t${STAR_Index_max_RAM_GB}\t$s\t${STAR_outFilterMismatchNoverLmax[0]}\t${STAR_outFilterMultimapNmax[0]}\t${STAR_outFilterMatchNminOverLread[0]}\t${STAR_outFilterMatchNmin[0]}\t${STAR_outFilterScoreMinOverLread[0]}\t${STAR_outFilterMismatchNoverLmax[1]}\t${STAR_outFilterMultimapNmax[1]}\t${STAR_outFilterMatchNminOverLread[1]}\t${STAR_outFilterMatchNmin[1]}\t${STAR_outFilterScoreMinOverLread[1]}\t$F\t$b\t$q\t$A\t$d"

	#                   1                   2                  3                  4                  5                  6                  7    8                        9                        10                       11   12                                      13                                 14                                       15                              16                                      17                                      18                                 19                                       20                              21                                      22   23   24   25   26   27   28   29   30
	passed_parameters=("${type_of_inputs}" "$(basename "$f")" "$(basename "$g")" "$(basename "$o")" "$(basename "$x")" "$(basename "$X")" "$H" "$STAR_Index_runThreadN" "$STAR_Align_runThreadN" "$STAR_Index_max_RAM_GB" "$s" "${STAR_outFilterMismatchNoverLmax[0]}" "${STAR_outFilterMultimapNmax[0]}" "${STAR_outFilterMatchNminOverLread[0]}" "${STAR_outFilterMatchNmin[0]}" "${STAR_outFilterScoreMinOverLread[0]}" "${STAR_outFilterMismatchNoverLmax[1]}" "${STAR_outFilterMultimapNmax[1]}" "${STAR_outFilterMatchNminOverLread[1]}" "${STAR_outFilterMatchNmin[1]}" "${STAR_outFilterScoreMinOverLread[1]}" "$T" "$O" "$p" "$P" "$F" "$b" "$q" "$A" "$d")

	### Process user inputs ###

	## Count the number of reads per each FASTQ sample
	declare -g -A original_total_fastq_reads #The -g flag ensures that the dictionary is a global-declared variable
	temp_decompressed_fastq_inputs=()

	# Un-gzip compressed FASTQs (currently, supports only '.gz' files)
	# This will be passed on as input for CURATE
	for i_i in "${!fastq_inputs[@]}"; do
		# Check if a FASTQ file ends with ".gz"
		fastq_input="${fastq_inputs[$i_i]}"
		# echo "Iterating over - $fastq_input"

		if [[ "$fastq_input" == *.gz ]]; then

			# Check that the G-Zipped file is at least 20 bytes
			# This is a safe check that ensures that it's not empty
			if [ "$(wc -c < "$set_original_fastqs_path/$fastq_input")" -ge 20 ]; then

				# By default, Linux commands remove the original compressed file after 
				# creating the de-compressed version

	        	# Strip the matching suffix '.gz' from the end and update the list
	        	# to include only the '.fastq'
	        	fastq="${fastq_input%.gz}"
	        	fastq_inputs[i_i]="$fastq"

	        	# De-compress while keeping the original GZIP file (and suppress any errors, if there are.)

	        	if [[ ! -f "$set_original_fastqs_path/$fastq" ]]; then
	        		# Add the de-compressed file to the list of files to be removed
	        		temp_decompressed_fastq_inputs+=("$set_original_fastqs_path/$fastq")
	        		gunzip -k "$set_original_fastqs_path/$fastq_input"
					echo "CURATE >> Successfully decompressed the FASTQ input - '$fastq_input' >> '$fastq'."
					echo "          The original compressed FASTQ.GZ is kept, and the decompressed file (.FASTQ) will be used as temporary input."
					echo "          Once the sample-based analysis is finished - the decompressed file (.FASTQ) will be removed."

					# Wait one second - to allow decompressing to complete
					sleep 1

	        	else
	        		issues_to_address=$((issues_to_address + 1))
	        		echo "CURATE >> FETAL ERROR! Failed to de-compress '$fastq_input' to '$fastq' because the name of the latter already exists."
	        		echo "          Please try removing either one of these files from the inputs directory - and then try again."
	        	fi				
			
			else
				issues_to_address=$((issues_to_address + 1))
				echo "CURATE >> The compressed file '$fastq_input' looks like an empty file!"
				echo "          Does it contain any FASTQ file contents? Please double-check this - and then try again."
			fi
			
		else
			fastq="$fastq_input"
		fi

		# Count the reads in each FASTQ sample

		# First, check that the FASTQ is not empty
		if [[ -s "$set_original_fastqs_path/$fastq" ]]; then
			count=$(cat "$set_original_fastqs_path/$fastq" | wc -l | awk '{print $1 / 4}')
			original_total_fastq_reads["$fastq"]="$count"	
    	else
			issues_to_address=$((issues_to_address + 1))
			echo "CURATE >> FETAL ERROR! The FASTQ file '$fastq' contains no reads or it might be corrupted."
			echo "          Please double-check this - and then try again."
    	fi

	done

	# Count the number of sequences and annotations in the original genome (Genome 0):
	# original_seq_count=$(grep -c ">" "$set_original_genome_fasta_path/$fasta_input")
	# original_annot_count=$(grep -v "^#" "$set_original_genome_gff3_path/$gff3_input" | wc -l)

	mapfile -t original_acc_seq_list < <(grep '^>' "$set_original_genome_fasta_path/$fasta_input" | cut -d' ' -f1 | sed 's/^>//' | sort -V)
	mapfile -t original_annot_list < <(awk '$0 !~ /^#/ {print $1}' "$set_original_genome_gff3_path/$gff3_input" | sort -V)
	mapfile -t unique_original_annot_list < <(printf "%s\n" "${original_annot_list[@]}" | uniq)

	original_seq_count="${#original_acc_seq_list[@]}"
	original_annot_count="${#original_annot_list[@]}"
	unique_original_annot_count="${#unique_original_annot_list[@]}"

	### Last quality check: 
	# Check that the inputs contain a minimal piece of information
	if [[ "$original_seq_count" -eq 0 ]]; then
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The FASTA sequence file '$fasta_input' contains no sequences!"
		echo "          It might be empty! Please double-check this - and then try again."
	fi

	if [[ "$original_annot_count" -eq 0 ]]; then
		issues_to_address=$((issues_to_address + 1))
		echo "CURATE >> FETAL ERROR! The GFF3 annotations file '$gff3_input' contains no annotations!"
		echo "          It might be empty! Please double-check this - and then try again."
	fi

	### STOP-SIGN CHECKPOINT
	if [[ "$issues_to_address" -gt 0 ]]; then
		echo "*** Please address ${issues_to_address} issue(s) involving one or more parameters (as mentioned above ^^) before proceeding."
		exit 1
	fi

    ### Quality Control and Debugging:
    # Mirror all output to a single log file (redirect stderr [2] to stdout [1] to the log file)
    time_date=$(date "+%H_%M-%d_%m_%Y")
    mkdir -p "${sample_root_path}/logs"
    path_to_log_file="${sample_root_path}/logs/final_${time_date}.out"
    # The parameter '-i' in "tee" is used to ignore interrupt signals
    # This is a useful practice which makes sure that all logs are captured (until the script terminates.)

    echo "CURATE >> Finished all integrity checks - we are ready to GO!"

    # Redirect all the initial logs to the temporary file
	cat "$temp_log" >> "$path_to_log_file"
	# tee -a is a flag that tells "tee" to append new logs to the already existing final logs file.
	exec > >(tee -a "$path_to_log_file") 2>&1
	
	# Exit the trap and remove the temporary output file
	trap - EXIT
	rm -f "$temp_log"

    echo ">>>>> Starting CURATE - Sample-based Analysis <<<<<"

    ### (4) Start the Job's stopwatch
	Job_Stopwatch "Job" "Start"

}

SeqTrim() {
	adap_input_file=$1
	adap_output_file=$2
	adapters_fasta=$3
	adap_min_readlen=$4
	adap_tsv_output_dir=$5

    adap_output_dir="$(dirname "$adap_output_file")"
    adap_tsv_output="${adap_tsv_output_dir}/Preprocessing_AdapTrim.tsv"
    tmp_preprocessing_log="${adap_tsv_output_dir}/tmp_preprocessing.log"

    ADAP_IDs=()
    ADAP_seqs=()
    ADAP_types=()
    ADAPs_5p=()
    ADAPs_3p=()

	while IFS= read -r line || [[ -n $line ]]; do
	    if [[ $line == *">"* ]]; then
	        header="${line#>}"
	    else
	        seq=$line
	        if [[ $header == *"5p"* ]]; then
	        	ADAP_types+=("5p")
	            ADAP_seqs+=("$seq")
	            ADAP_IDs+=("$header")
	            ADAPs_5p+=("'${header}' - '${seq}'")
	        elif [[ $header == *"3p"* ]]; then
	        	ADAP_types+=("3p")
	            ADAP_seqs+=("$seq")
	            ADAP_IDs+=("$header")
	            ADAPs_3p+=("'${header}' - '${seq}'")
	        fi
	    fi
	done < "$adapters_fasta"

	for adap_type in "${ADAP_types[@]}"; do
	    [[ "$adap_type" == "5p" ]] && ((ADAP_5p_count++))
	    [[ "$adap_type" == "3p" ]] && ((ADAP_3p_count++))
	done

	echo "----------------- SeqTrim (Adapter Trimming) Utility -----------------"
	echo ""
	echo "Adapters FASTA Reference:  '${adapters_fasta}'"
	echo "FASTQ Preprocessed Input:  '${adap_input_file}'"
	echo "FASTQ Preprocessed Output: '${adap_output_file}'"
	echo "Output directory (TSV report): '${adap_tsv_output_dir}'"
	echo ""
	echo "Min read length threshold after trimming: ${adap_min_readlen} bp"
	echo ""
	echo "${#ADAP_IDs[@]} adapter sequence(s) were extracted, containing:"
	echo "  ${#ADAPs_5p[@]} adapters (5'-based), containing:"
	for adap in "${ADAPs_5p[@]}"; do
		echo "    $adap"
	done
	echo ""
	echo "  ${#ADAPs_3p[@]} adapters (3'-based), containing:"
	for adap in "${ADAPs_3p[@]}"; do
		echo "    $adap"
	done
	echo ""
	echo "-----------------------------------------------------------------------"

	echo ""
	echo "Adapter Trimming >> Starting to trim the reads based on ${#ADAP_IDs[@]} adapter(s)..."

	echo -e "Adapter_ID\tAdapter_seq\tAdapter_type\tBefore\tAfter\tDropped\tTrimmed\tUntrimmed\tMean_len_before\tMean_len_after\tMean_trimmed_len\tMean_trimmed_times\tMin_trimmed_times\tMax_trimmed_times" > "$adap_tsv_output"

	for i in "${!ADAP_IDs[@]}"; do

		if [[ "$i" -eq 0 ]]; then
			iterable_input_file="$adap_input_file"
		else
			iterable_input_file="${adap_output_dir}/Unmapped_temp_adap_trim_${i}.fastq"
		fi

		iterable_output_file="${adap_output_dir}/Unmapped_temp_adap_trim_$((i + 1)).fastq"

		adap_id="${ADAP_IDs[$i]}"
		adap_seq="${ADAP_seqs[$i]}"
		adap_type="${ADAP_types[$i]}"

		echo "* Scanning reads for the adapter '${adap_seq}' (${adap_id})..."

		awk -v adap_id="$adap_id" -v adap_seq="$adap_seq" -v adap_type="$adap_type" -v mlen="$adap_min_readlen" -v adap_tsv_output="$adap_tsv_output" -v tmp_preprocessing_log="$tmp_preprocessing_log" '
		BEGIN { 
		    OFS="\t" # Sets the separation to TSV
		    before_reads_count=0; after_reads_count=0; dropped_reads_count=0; trimmed_reads_count=0; untrimmed_reads_count=0; total_len_before=0; total_len_after=0; total_trimmed_len=0; total_trimmed_times=0; max_trimmed_times=0;
		}
		{
		    header=$0; getline seq; getline plus; getline qual;
		    before_reads_count++;
		    total_len_before += length(seq);
		    start_seq = seq; # Keep original for debug display
		    start_len = length(seq);
		    
		    current_read_trim_count = 0;
		    first_3p_idx = 0; # The index of the first position of 3p adapter (where it starts)
		    last_5p_end = 0; # The index of the last position of 5p adapter (where it ends)
		    search_pos = 1;

		    # --- THE SLIDING ANCHOR LOOP ---
		    while (search_pos <= length(seq)) {
		        # Search in the remaining part of the string
		        match_idx = index(substr(seq, search_pos), adap_seq);
		        
		        if (match_idx == 0) break; 

		        current_read_trim_count++;
		        abs_idx = search_pos + match_idx - 1;
		        
		        # DEBUG: Report every hit found
		        # printf "  [HIT %d] Found at pos %d\n", current_read_trim_count, abs_idx > "/dev/stderr"

		        if (adap_type == "3p") {
		            if (current_read_trim_count == 1) first_3p_idx = abs_idx;
		            search_pos = abs_idx + length(adap_seq);
		        } else if (adap_type == "5p") {
		            last_5p_end = abs_idx + length(adap_seq) - 1;
		            search_pos = last_5p_end + 1;
		        }
		    }

		    # --- THE PHYSICAL TRIM ---
		    if (current_read_trim_count > 0) {

		        # 3p Adapter Slicing: [Gene][3p Adapter][Junk]
		        # Slices the read & quality fr
		        if (adap_type == "3p") {
		            seq = substr(seq, 1, first_3p_idx - 1);
		            qual = substr(qual, 1, first_3p_idx - 1);
		        } else if (adap_type == "5p") {
		            seq = substr(seq, last_5p_end + 1);
		            qual = substr(qual, last_5p_end + 1);
		        }

		        total_trimmed_times += current_read_trim_count
		        trimmed_reads_count++;

		        trimmed_len = (start_len - length(seq));
		        total_trimmed_len += trimmed_len;

		        # Detect the max number of times that an adapter was found & trimmed
			    if (current_read_trim_count > max_trimmed_times) {
			        max_trimmed_times = current_read_trim_count;
			    }

			    # Detect the min number of times that an adapter was found & trimmed
				if (trimmed_reads_count == 1 || current_read_trim_count < min_trimmed_times) {
				    min_trimmed_times = current_read_trim_count;
				}

		        # DEBUG: Show the transformation
		        # printf "  [TRIM] Read: %s\n", header > "/dev/stderr"
		        # printf "  [TRIM] Before: %s\n", start_seq > "/dev/stderr"
		        # printf "  [TRIM] After:  %s\n", seq > "/dev/stderr"
		        # printf "  [TRIM] Removed %d bases by trimming %d adapters.\n\n", trimmed_len, current_read_trim_count > "/dev/stderr"
		    } else {
		    	untrimmed_reads_count++;
		    }

		    # Output the trimmed read to the processed FASTQ, as long as it is above the min length threshold
		    if (length(seq) >= mlen) {
		        printf("%s\n%s\n%s\n%s\n", header, seq, plus, qual);
		        after_reads_count++;
		        total_len_after += length(seq);
		    } else {
		    	dropped_reads_count++;
		    }

		}
	    END {

	    	mean_len_before = (before_reads_count > 0) ? (total_len_before / before_reads_count) : 0;
	    	mean_len_after = (after_reads_count > 0) ? (total_len_after / after_reads_count) : 0;
	    	mean_trimmed_len = (trimmed_reads_count > 0) ? (total_trimmed_len / trimmed_reads_count) : 0;
	    	mean_trimmed_times = (trimmed_reads_count > 0) ? (total_trimmed_times / trimmed_reads_count) : 0;
	    	print adap_id, adap_seq, adap_type, before_reads_count, after_reads_count, dropped_reads_count, trimmed_reads_count, untrimmed_reads_count, mean_len_before, mean_len_after, mean_trimmed_len, mean_trimmed_times, min_trimmed_times, max_trimmed_times >> adap_tsv_output

	    	printf "  * %d before, %d after, %d dropped, %d trimmed, %d [bp] mean trimmed length, %d mean trimmed times, %d min trimmed times, %d max trimmed times\n", before_reads_count, after_reads_count, dropped_reads_count, trimmed_reads_count, mean_trimmed_len, mean_trimmed_times, min_trimmed_times, max_trimmed_times > "/dev/stderr"

	    	print after_reads_count > tmp_preprocessing_log

		}' "$iterable_input_file" > "$iterable_output_file"

		read -r after_reads_count < "$tmp_preprocessing_log"

		rm "$tmp_preprocessing_log"

		if [[ "$((i + 1))" -eq "${#ADAP_IDs[@]}" ]]; then
			mv "$iterable_output_file" "$adap_output_file"
		fi
		
		if [[ "$((i + 1))" -gt 1 ]]; then
			rm "$iterable_input_file"
		fi

	    if [[ "$after_reads_count" -eq 0 ]]; then
	    	echo "CURATE >> Following trimming with '$adap_seq' ($adap_id) - no reads have remained for further downstream processing."
	    	echo "          To avoid further errors - the job will be brought to a halt."
	    	break
	    fi

	done

	echo "Adapter Trimming >> Following trimming with ${#ADAP_IDs[@]} adapter(s) - ${after_reads_count} reads have remained (survived)"

}

Suspected_Signal_Classifier() {

	local in_fastq="$1"
	local out_fastq="$2"
	local out_dir="$3"

	awk -v rules="$rules_of_suspected_sources" -v out_dir="$out_dir" '
	function scan_enriched(seq, base, min_total, min_consec, max_mismatches, search_direction, search_type, i, pos, q_base, window_size, mismatching_bases, match_run, longest_match_run) {

		len = length(seq)

		# If the read length is 0, return 0
		if (len == 0) return 0

	    if (search_direction == "F") {
	    	start=1; step = 1
	    } else {
	    	start=len; step = -1 
	    }

	    window_size=0         # Total bases in the current expandable window of search
	    mismatching_bases=0   # Current number of bases that do NOT match to the query base in the window
	    match_run=0           # Current number of bases that are counted as matching 
	    longest_match_run=0   # The longest window
	    final_run=0           # Represents the final window size that is retrieved (after scanning the entire read)
	    # detection_state=0
	    last_match_pos=0      # The last position where a match occured

	    # print "DEBUG: Seq -", seq, "Raw Length:", len, "Dir:", search_direction > "/dev/stderr"

	    if (search_type == "tail") {
	    	window_start_pos=start
	    }

	    for (i = 1; i <= len; i++) {
	    	pos = start + ((i - 1) * step)
	    	q_base = substr(seq, pos, 1)

	    	if (base == q_base) {
	    		last_match_pos=pos
	    		match_run++
	    		if (match_run > longest_match_run) {
	    			longest_match_run = match_run
	    		}

		    	# Grow the window size with every base
		    	if (match_run == 1 && search_type != "tail") {
		    		window_start_pos = pos
		    	}

	    	} else {
	    		mismatching_bases++
	    		match_run=0
	    	}
	    	
	    	### Calculate the absolute value of the window size, based on the direction:
	    	# If search direction is "Forward", then: last_match_pos >= window_start_pos
	    	# Else, if search direction is "Reverse", then: last_match_pos < window_start_pos

	    	if (search_direction == "F") {
	    		window_size = last_match_pos - window_start_pos + 1
	    	} else {
	    		window_size = window_start_pos - last_match_pos + 1
	    	}

	    	### Check for pattern matches in the window

	    	## (1) If the window reaches at least X mismatches, then:
	    	#      >> If search search_type is "tail"-based, break the loop, since the mismatches signify a possible
	    	#         signal that is non-anchored to either end (5p or 3p) and not attributed to a tolerable noise
	    	#      >> If search search_type is "region"-based, reset the window-related variables and keep searching 
	    	#         in the read

	    	if (mismatching_bases > max_mismatches) {
	    		if (search_type == "tail") {
	    			# if (search_direction == "F") {
	    			# 	print "Rev dir detected: Seq -", seq, "Raw Length:", len, "Mismatches:", mismatching_bases, "Max mismatches:", max_mismatches > "/dev/stderr"
	    			# }
	    			# continue
	    			break
	    		} else {
	    			window_size=0; mismatching_bases=0; match_run=0; longest_match_run=0; window_start_pos=pos
	    			continue
	    		}
	    	}

	    	## (2) Suspected signal evaluation
	    	# A window can be flagged as a suspected biological signal if:
	    	# * Window size >= Min window size
	    	# * Longest match run >= Min match run 

	    	if (window_size >= min_total && longest_match_run >= min_consec) {
	    		final_run=window_size
	    		# detection_state=1
	    	}

	    }

	    # print "DEBUG: Seq ", seq, "has a region that is", longest_match_len, "bp long;", matching_bases, "matches", mismatching_bases, "mismatches" > "/dev/stderr"
	    return final_run

	}

	BEGIN {
	    FS="\n"; OFS="\t"

	    ## Create the header for Unmapped_suspected_sources.tsv ##
	          #1        #2        #3        #4        #5        #6        #7         #8              #9              #10             #11             #12              #13         #14             #15
	    print "Read_ID","Raw_len","pA3_Raw","pT5_Raw","pT3_Raw","pA5_Raw","rich_Raw","pA3_Processed","pT5_Processed","pT3_Processed","pA5_Processed","rich_Processed","Delta_len","Processed_len","Suspected_source"

	    # Split the rules string to an array of elements named "r_arr" separated by ";" (delimiter), 
	    # and then store the number of elements in "n"

	    read_counts["Unknown"]=0

	    rules_count=split(rules, r_arr, ";")

	    printf "CURATE >> The preprocessed reads will be scanned against %d query source(s) as suspected biological signal(s):\n", rules_count > "/dev/stderr"

	    for (i = 1; i <= rules_count; i++) {

	    	# print "DEBUG: Loop start i=" i " Rule in r_arr: " r_arr[i] > "/dev/stderr"

	    	# Split the element in "r_arr[i]" to an array "kv" separated by "="
	        split(r_arr[i], kv, "=") 
	        rule_id=kv[1] # Access the rule_id
	        split(kv[2], p, ",")

	        rule_names[i]=rule_id
	        base[rule_id]=p[1]
	        search_direction[rule_id]=p[2]
	        search_type[rule_id]=p[3]
	        min_total[rule_id]=p[4]
	        min_consecutive[rule_id]=p[5]
	        max_mismatches[rule_id] = p[6]
	        
	        read_counts[rule_id]=0

	       	if (search_direction[rule_id] == "F") {
	       		search_direction_detailed="Forward; 5p --> 3p"
	       	} else {
	       		search_direction_detailed="Reverse; 3p --> 5p"
	       	}

	        printf " ## (%s) %s ##\n", i, rule_id > "/dev/stderr"
	        printf "  Query base: %s\n", base[rule_id] > "/dev/stderr"
	        printf "  Search direction: %s (%s)\n", search_direction[rule_id], search_direction_detailed > "/dev/stderr"
	        printf "  Search type: %s\n", search_type[rule_id] > "/dev/stderr"
	        printf "  Min total bases: %s\n", min_total[rule_id] > "/dev/stderr"
	        printf "  Min consecutive bases: %s\n", min_consecutive[rule_id] > "/dev/stderr"
	        printf "  Max mismatched bases: %s\n\n", max_mismatches[rule_id] > "/dev/stderr"

	        # Reset the FASTQ specific file outputs
	        out_fastq=out_dir "/Unmapped_suspected_" rule_id ".fastq"
	        printf("") > out_fastq

	        # print "DEBUG: Loop end i=" i " Rule_ID set to: " rule_id > "/dev/stderr"
	    }

	    # Reset the Unknown FASTQ output
	    out_fastq=out_dir "/Unmapped_suspected_Unknown.fastq"
		printf("") > out_fastq
	}

	### --------------------------------------------------------- ###
	### Read Unprocessed FASTQ - Unmapped_unprocessed.out.mate1   ###
	### --------------------------------------------------------- ###

	NR==FNR {
	    header=$0
	    getline seq
	    getline plus
	    getline qual

	    id=substr(header,2)
	    sub(/ .*/,"",id)

	    ## Create a dictionary of raw reads IDs to sequences
	    raw_seq[id]=seq
	    next
	}

	### --------------------------------------------------------- ###
	### Read processed FASTQ - Unmapped_proccessed.out.mate1      ###
	### And lookup the original reads                             ###
	### --------------------------------------------------------- ###

	{
	    header=$0
	    getline seq
	    getline plus
	    getline qual

	    id=substr(header,2)
	    sub(/ .*/,"",id)

	    ## Create a dictionary of processed reads IDs to sequences
	    ## This dictionary is a subset out of all the Unprocessed FASTQ

	    raw=raw_seq[id]
	    raw_len=length(raw)
	    proc_seq=seq
	    proc_len=length(proc_seq)

	    delta=raw_len - proc_len

	    ## Set default values
	    source="Unknown"
	    pA3_raw=0; pT5_raw=0; pT3_raw=0; pA5_raw=0
	    pA3_processed=0; pT5_processed=0; pT3_processed=0; pA5_processed=0
	    rich_raw=0; rich_processed=0

	    ### ---------------------------------------------------------- ###
	    ### Iterate over the rules & check if the conditions meet them ###
	    ### ---------------------------------------------------------- ###
	    
	    # printf "  Total length of rules: %s\n\n", rules_count > "/dev/stderr"
		# for (i = 1; i <= rules_count; i++) {
		# 	rule_id=rule_names[i]
		#     print "Key: " i " | Value: " rule_id > "/dev/stderr"
		# }

	    for (i = 1; i <= rules_count; i++) {
	        rule_id=rule_names[i]

	        # print "Key: " i " | Value: " rule_id > "/dev/stderr"

		    raw_seq_run = scan_enriched(raw, base[rule_id], min_total[rule_id], min_consecutive[rule_id], max_mismatches[rule_id], search_direction[rule_id], search_type[rule_id])
		    preprocessed_seq_run = scan_enriched(proc_seq, base[rule_id], min_total[rule_id], min_consecutive[rule_id], max_mismatches[rule_id], search_direction[rule_id], search_type[rule_id])

		    # print rule_id > "/dev/stderr"

		    if (base[rule_id]=="A" && search_direction[rule_id]=="R" && search_type[rule_id] == "tail") {
		    	pA3_raw=raw_seq_run
		    	pA3_processed=preprocessed_seq_run
		    }
		    else if (base[rule_id]=="T" && search_direction[rule_id]=="F" && search_type[rule_id] == "tail") {
		    	pT5_raw=raw_seq_run
		    	pT5_processed=preprocessed_seq_run
		    }
			else if (base[rule_id]=="T" && search_direction[rule_id]=="R" && search_type[rule_id] == "tail") {
				pT3_raw=raw_seq_run
				pT3_processed=preprocessed_seq_run
			}
			else if (base[rule_id]=="A" && search_direction[rule_id]=="F" && search_type[rule_id] == "tail") {
				pA5_raw=raw_seq_run
				pA5_processed=preprocessed_seq_run
			}
			else if (search_type[rule_id] != "tail") {
				rich_raw=raw_seq_run
				rich_processed=preprocessed_seq_run	
			}

		    if (raw_seq_run >= min_total[rule_id] && preprocessed_seq_run >= min_total[rule_id]) {
		    	source = rule_id
		    	read_counts[source]++
		    	break
		    }

	    }

	    if (source == "Unknown") {
	    	read_counts[source]++
	    }

	    ### ------------------ ###
	    ### Output the results ###
	    ### ------------------ ###

	    ### Output to Unmapped_suspected_sources.tsv ###

	          #1 #2      #3      #4      #5      #6      #7       #8            #9            #10           #11           #12            #13   #14      #15
	    print id,raw_len,pA3_raw,pT5_raw,pT3_raw,pA5_raw,rich_raw,pA3_processed,pT5_processed,pT3_processed,pA5_processed,rich_processed,delta,proc_len,source

	    ### Output to Unmapped_suspected_[SOURCE].fastq ###
	    
	    # This creates a FASTQ per each suspected biological source
	    # It includes also a FASTQ file of an Unknown source

		out_fastq=out_dir "/Unmapped_suspected_" source ".fastq"
		print header >> out_fastq
		print proc_seq >> out_fastq
		print plus >> out_fastq
		print qual >> out_fastq

	}

	END {
		if (length(read_counts) >= 0) {

			printf "Done!\n\n" > "/dev/stderr"

			total_sources = rules_count + 1
			rule_names[total_sources]="Unknown"

		    printf "========================== Read counts per source ==========================\n" > "/dev/stderr"
		    printf "Suspected Signal Classification is complete!\n\n" > "/dev/stderr"
		    printf "%d sources at total, containing:\n", total_sources > "/dev/stderr"
		    printf "  %d known (suspected) source(s):\n", rules_count > "/dev/stderr"

		    for (i = 1; i <= total_sources; i++) {
		    	rule_id=rule_names[i]
		        out_fastq="Unmapped_suspected_" rule_id ".fastq"

		        if (rule_id == "Unknown" && read_counts[rule_id] > 0) {
		        	printf "  1 unknown source:\n" > "/dev/stderr"
		        }

		        printf "    (%s) %s\t>> %s reads\t(%s)\n", i, rule_id, read_counts[rule_id], out_fastq  > "/dev/stderr"

		        ## If "Unmapped_suspected_[SOURCE].fastq" has 0 reads (empty), remove the file from the outputs
		        if (read_counts[rule_id] == 0) {
		        	printf "    ^^ This FASTQ output has 0 reads; it will be cleaned up.\n" > "/dev/stderr"
		        	system("rm -f " out_dir "/" out_fastq)
		        }

		    }
		    printf "============================================================================\n" > "/dev/stderr"

		}

	}

	' "$in_fastq" "$out_fastq" > "$out_dir/Unmapped_suspected_sources.tsv"
}

Preprocessing() {

    # Define the variables locally
    local c_in_path="$1"
    local c_out_path="$2"

	declare -A contamination_seq_refs
	declare -A -g low_comp_regions

    # Split the string by commas into a temporary array
    local preprocessing_input="$3"

	# Mapfile function ensures that each utility key-value pair is correctly split by ",".
	# It is a crucial function that handles also a complex user input (e.g., LowComplexity-related regex patterns)
	# This is how it works:
	# 1) preprocessing_input is taken as input
	# 2) perl function looks for two patterns ("lookahead") at the same time:
	#    - Any character that is not part of a regex ('=' or ',')
	#    - An equal sign ('=') that follows that parameter
	# 3) Once a match is found, it will split the key-value pair by "," before the next parameter
	mapfile -t utility_keys_values < <(echo "$preprocessing_input" | perl -pe 's/,(?=[^=,]+=)/\n/g')

	for key_value_pair in "${utility_keys_values[@]}"; do

		# # Extract the keys and values for each utility:
		# # - Extract the keys to a utility "to-execute" list
		# # - Extract the matching-key values to variables that the pipeline can understand

		# if [[ "$key_value_pair" == *"="* ]]; then
			
		local utility_key="${key_value_pair%%=*}"
		local utility_value="${key_value_pair#*=}"
		IFS=':' read -ra utility_sub_values <<< "$utility_value"

	   	utility_list+=("$utility_key")

	    # Assign the values of the keys to variables
	    if [[ "$utility_key" == "Trimmomatic" ]]; then
	    	sliding_window_size="${utility_sub_values[0]}"
	       	min_quality_threshold="${utility_sub_values[1]}"
	   	elif [[ "$utility_key" == "3p_Repeats" ]]; then
	    	filter_3p_repeats_thr_per="$utility_value"
	   	elif [[ "$utility_key" == "N_Content" ]]; then
	   		filter_seqs_by_N_thr_per="$utility_value"
	    elif [[ "$utility_key" == "MinLength" ]]; then
	   		filter_min_length_thr="$utility_value"
	   	elif [[ "$utility_key" == *"Bowtie2"* ]]; then
	   		IFS='-' read -r -a utility_sub_keys <<< "$utility_key"
	    	local contamination_seq_name="${utility_sub_keys[1]}"
	    	contamination_seq_refs["$contamination_seq_name"]="$utility_value"
	    elif [[ "$utility_key" == *"LowComplexity"* ]]; then
	   		IFS='-' read -r -a utility_sub_keys <<< "$utility_key"
	    	local low_comp_id="${utility_sub_keys[1]}"
	   		low_comp_regions["$low_comp_id"]="$utility_value"
	   	elif [[ "$utility_key" == *"SeqTrim"* ]]; then
	   		IFS='-' read -r -a utility_sub_keys <<< "$utility_key"
	   		local adap_min_len_thr_input="${utility_sub_keys[1]}"
	   		local adapters_fasta_input="$utility_value"
	   		adapters_fasta_count=$(grep -c "^>" "$adapters_fasta_input")
	   	fi

	done

    shift 3  # Remove the first 3 args to let the function accept other arguments as an array
    local -a c_files=( $@ ) # Let the function accept all other arguments as an array

    echo ""
    echo "Sample Preprocessing is Enabled!"
    echo ""
    # Check that all function arguments are given properly
    if [[ -z "$c_in_path" ]]; then
        echo "Samples Preprocessing Notice >>" 
        echo "The input path for the FASTQ file(s) is missing! The function will assume that the intention is to run in the current working directory."
    fi
    if [[ -z "$c_out_path" ]]; then
        echo "Samples Preprocessing Notice >>"
        echo "The output path for the FASTQ file(s) is missing! The function will assume that the intention is to run in the current working directory."
    fi
    if [[ -z "${#utility_list[@]}" ]]; then
        echo "Samples Preprocessing Error >>"
        echo "The preprocessing procedure for the FASTQ file(s) is missing! Please check this and try again."
        exit 1
    fi
    if [[ "${#c_files[@]}" -eq 0 ]]; then
        echo "Samples Preprocessing Error >>"
        echo "No inputs were given to the preprocessing function! Please check this and try again."
        exit 1
    fi

    # Define the result variable (as global)
    c_processed_files=()
    local p_counter=0
    local c_temp_files=()

    # Ensure that the output directory exists
    mkdir -p "$c_out_path"

    action_count=0
    echo "== Listing the Preprocessing Procedure (All utilities) =="
    for c_action in "${utility_list[@]}"; do
        action_count=$((action_count + 1))
        echo "(${action_count}) ${c_action}"
    done
    echo ""
    echo "== Listing FASTQ samples that will be preprocessed (inputs) =="
    for i in "${!c_files[@]}"; do
        # Retrieve the number of fastq reads for each sample (.fastq) file
        echo "Sample #$((i + 1)): ${c_files[i]}"
    done

    if [[ "$preprocessing_delete_intermediates" == true ]]; then
    	echo "* Preprocessing intermediate files will be removed"
    else
		echo "* Preprocessing intermediate files won't be removed"
    fi

    if [[ "$preprocessing_fastQC_reports" == true ]]; then
    	echo "* ${#utility_list[@]} preprocessing FastQC reports will be generated"
    else
    	echo "* Preprocessing FastQC reports won't be generated"
    fi

    if [[ "$preprocessing_processed_output" == true ]]; then
    	echo "* Preprocessing output will be saved to the 'outputs' directory"
    else
    	echo "* Preprocessing output won't be saved to the 'outputs' directory"
    fi

    echo ""
    echo "== Initiating the preprocessing procedure =="
    # Iterate over each sample

    for c_file in "${c_files[@]}"; do
        
        # Initialize specific parameters per sample 
        local c_file_base_original="${c_file%%.*}" # e.g., "Unmapped" or "RNAseq_S1"
        
        # Iterate over each cleanup procedure
        for a_i in "${!utility_list[@]}"; do
            local action=${utility_list[$a_i]}

            # If the current preprocessing step is not first
            if [[ "$a_i" -gt 0 ]]; then
                local c_in_file="${c_temp_out_file}"
                local c_in_path="${c_out_path}"
            # Otherwise, consider it as first
            else
                local c_in_file="${c_file}"
            fi

            # Extract the base and extension names
            local c_file_base="${c_in_file%%.*}" # e.g., "Unmapped" or "RNAseq_S1"
            local c_file_ext="${c_in_file#*.}" # e.g., "out.mate1" or "fastq"

            local c_temp_out_file="${c_file_base_original}_${action}.${c_file_ext}"

            echo "Step $((a_i + 1))/${#utility_list[@]} >> '${c_file}' is now being preprocessed with ${action}..." 
            echo ""

            ######## DANGER ZONE! Non-modifiable block of code (above ^^^) ########

            ## ====================== Pre-processing guidelines: ======================
            # In this block of code, you may safely modify or add additonal layers of preprocessing of your own.
            # However, when you do so, please adhere to the following rules:
            # - You MAY modify any part of the pre-processing actions in this marked block of code, 
            #   and add cleaning/preprocessing steps of your own.
            # - You may NOT modify other parts of this function; otherwise, it would break it.
            # - Every preprocessing step should be written inside an "if"-"elif" block format as shown in the examples.
            #   ^^ Please make sure that the condition block ends with "fi"
            # - Note that FastQC creates a ZIP and an HTML outputs; so the command requires 
            # - When writing the commands, inputs and outputs should be referred to as follows:
            #   --> '$c_in_file' - corresponding to the original input file name,
            #       ^^ This variable will be re-assigned with the name of the temporary output file (if multiple steps are used) 
            #          Also, please bear in mind that the function handles only one FASTQ file at a time.
            #   --> '$c_in_path' - corresponding to the original input directory
            #   --> '$c_temp_out_file' - corresponding to the temporary file created
            #       ^^ Temporary files are used because it allows each sample to go through multiple layers of pre-processing
            #          After all preprocessing steps, they will be removed and replaced with the final processed file:
            #          sample.fastq --> sample_processed.fastq
            #          If FastQC is the last step, then the outputs will be: sample_processed_fastqc.(zip/html)
            #
            # Remarks about calling the function:
            # - You are free to decide what preprocessing actions will run, and in what order.
            #   ^^ This means that you don't have to run all steps; select-steps can be chosen in any order
            # - When running multiple steps, if you wish to use FastQC too, it should always be the last one to be EXECUTED. 
            # - The function expects the following input arguments in the following order:
            #   --> (1) The input directory 
            #   --> (2) The output directory
            #   --> (3) The preprocessing procedure, separated by arrows ">" (e.g., "FastP>Trimmomatic>FastQC")
            #   --> (4) The input files, given as an array (e.g., '("sample1.fastq", "sample2.fastq" ... "sample_n.fastq")')
            # - After calling the function, the list processed files will be saved as an array in the global variable 'c_processed_files',
            #   which can be referred to at any time.
            ## ==========================================================================

            ######## Safe-to-be-modified block of code (below VVVV) ########

            # FastP:
            if [[ "$action" == "FastP" ]]; then 
                #-i --> Input; -o --> Output of the processed file; -h --> HTML report; -j --> JSON report
                # By default, FastP reports are not generated - but it can changed by modifying "/dev/null",
                # which prevents their creation through the parameters "-h" and "-j"

                # Quality and Length filters in FastP are enabled by default - but CURATE will have them disabled:
                # -Q --> Disables the quality filter
                #        It means: FastP won't be able to discard reads based on low-phred scores
                # -L --> Disables the length filter
                #        It means: FastP won't be able to discard reads based on reads that
                #        become too short following trimming (of adapters, for instance.)
                
                # Poly-G can appear in RNA-seq read tails (3') given that 'G' means no signal, so they should be trimmed off.
                # CURATE will use FastP's default minimum value for Poly-G trimming (10 bp)
                fastp -i "$c_in_path/$c_in_file" -o "$c_out_path/$c_temp_out_file" -Q -L -g -h /dev/null -j /dev/null

            # Trimmomatic:
            elif [[ "$action" == "Trimmomatic" ]]; then
                trimmomatic SE -threads 8 \
                "$c_in_path/$c_in_file" "$c_out_path/$c_temp_out_file" \
                "SLIDINGWINDOW:${sliding_window_size}:${min_quality_threshold}"

            # # FastQC:
            # elif [[ "$action" == "FastQC" ]]; then
            #     fastqc -o "$c_out_path" -t 2 "$c_in_path/$c_in_file"

            # 3'-Repeats:
            elif [[ "$action" == "3p_Repeats" ]]; then
                # To clean N-content, the 'awk' follows these steps:
                # -> Dynamically assigns read-specific variables:
                #    to count the read length (seq_len) and the number of N-bases (n_count)
                # -> Checks if 3'-base repeats reaches the minimal threshold
                # -> Drops the read (keep=0) if threshold is crossed; otherwise, it will be kept (keep=1)

                awk -v filter_3p_repeats_thr_per="$filter_3p_repeats_thr_per" '{
                    # To prevent the read-block reshuffling, each read-sequence is read by 4-line block in order
                    id_header=$0
                    getline read_seq
                    getline plus_sign
                    getline quality_scores

                    # Calculate the read length, assign temporary variable to the read, and find its N-content frequency 
                    read_len=length(read_seq)
                    tmp_seq=read_seq
                    repeated_bases=int(read_len * filter_3p_repeats_thr_per / 100) 

                    # The read is dropped if either one of these conditions evaluates to true:
                    # --> Read length is 0 OR:
                    # --> % of 3p-repeats crosses the threshold 
                    # Otherwise, it will be kept.
                    if (read_len > 0 && (read_seq !~ "(C{" repeated_bases ",}|G{" repeated_bases ",}|T{" repeated_bases ",})$")) {
                        print id_header
                        print read_seq
                        print plus_sign
                        print quality_scores
                    }
                }' "$c_in_path/$c_in_file" > "$c_out_path/$c_temp_out_file"

            # N-Content:
            elif [[ "$action" == "N_Content" ]]; then
                # To clean N-content, the 'awk' follows these steps:
                # -> Dynamically assigns read-specific variables:
                #    to count the read length (seq_len) and the number of N-bases (n_count)
                # -> Checks if N-content % representation reaches the minimal threshold
                # -> Drops the read (keep=0) if threshold is crossed; otherwise, it will be kept (keep=1)

                awk -v filter_seqs_by_N_thr_per="$filter_seqs_by_N_thr_per" '{
                    # To prevent the read-block reshuffling, each read-sequence is read by 4-line block in order
                    id_header=$0
                    getline read_seq
                    getline plus_sign
                    getline quality_scores

                    # Calculate the read length, assign temporary variable to the read, and find its N-content frequency 
                    read_len=length(read_seq)
                    tmp_seq=read_seq
                    n_count=gsub(/[Nn]/, "", tmp_seq)
                    n_per=(n_count * 100 / read_len)

                    # The read is dropped if either one of these conditions evaluates to true:
                    # --> Read length is 0 OR:
                    # --> N-content representation crosses the threshold
                    # Otherwise, it will be kept.
                    if (read_len > 0 && n_per <= filter_seqs_by_N_thr_per) {
                        print id_header
                        print read_seq
                        print plus_sign
                        print quality_scores
                    }
                }' "$c_in_path/$c_in_file" > "$c_out_path/$c_temp_out_file"

            # Minimum Length:
            elif [[ "$action" == "MinLength" ]]; then
                # To clean N-content, the 'awk' follows these steps:
                # -> Dynamically assigns read-specific variables:
                #    to count the read length (seq_len) 
                # -> Checks if the read's length reaches the minimal threshold
                # -> Drops the read (keep=0) if threshold is crossed; otherwise, it will be kept (keep=1)

                awk -v filter_min_length_thr="$filter_min_length_thr" '{
                    # To prevent the read-block reshuffling, each read-sequence is read by 4-line block in order
                    id_header=$0
                    getline read_seq
                    getline plus_sign
                    getline quality_scores

                    # Calculate the read length
                    read_len=length(read_seq)

                    # The read is dropped if either one of these conditions evaluates to true:
                    # --> Read length is lower than the threshold
                    # Otherwise, it will be kept.
                    if (read_len >= filter_min_length_thr) {
                        print id_header
                        print read_seq
                        print plus_sign
                        print quality_scores
                    }
                }' "$c_in_path/$c_in_file" > "$c_out_path/$c_temp_out_file"

            # Contamination Sequences
            elif [[ "$action" == *"Bowtie2"* ]]; then
                # Converts the abundant seqs action to a list to retrieve the type of reference
                IFS='-' read -r -a abundant_seq_ref_name <<< "$action"
                contamination_seq_name="${abundant_seq_ref_name[1]}"

                # Extract the reference path based on the extracted reference name:
                echo "Reference name: $contamination_seq_name"
                echo "Reference path: ${contamination_seq_refs["$contamination_seq_name"]}"
                abundant_seq_ref_path="${contamination_seq_refs["$contamination_seq_name"]}"

                # Carry out the mapping of the FASTQ sample against the contamination reference.
                # Unmapped reads will be extracted to output; mapping reads will be discarded.
                bowtie2 -x "$abundant_seq_ref_path" -U "$c_in_path/$c_in_file" --un "$c_out_path/$c_temp_out_file" \
                --no-head --no-sq -S /dev/null

            # Low-Complexity Sequences
            elif [[ "$action" == *"LowComplexity"* ]]; then
                # Converts the abundant seqs action to a list to retrieve the type of reference
                IFS='-' read -r -a low_comp_array <<< "$action"

                # Region to detect:
                low_comp_id="${low_comp_array[1]}"
                low_comp_region="${low_comp_regions["$low_comp_id"]}"

                echo "Low Complexity Filter will now scan the sample for the following region / pattern:"
                echo "${low_comp_id} --> '${low_comp_region}'"

                awk -v low_comp_region="$low_comp_region" '{
                    # To prevent the read-block reshuffling, each read-sequence is read by 4-line block in order
                    id_header=$0
                    getline read_seq
                    getline plus_sign
                    getline quality_scores

                    # Calculate the read length
                    read_len=length(read_seq)

                    # The read is dropped if either one of these conditions evaluates to true:
                    # --> Read contains a sub-string that matches to the pattern
                    # Otherwise (if it does not match the pattern), it will be kept
                    if (read_seq !~ low_comp_region) {
                        print id_header
                        print read_seq
                        print plus_sign
                        print quality_scores
                    }
                }' "$c_in_path/$c_in_file" > "$c_out_path/$c_temp_out_file"

            elif [[ "$action" == *"SeqTrim"* ]]; then
            	
            	## Execute CURATE's built-in "SeqTrim" function:
            	# 1st arg = FASTQ processed input
            	# 2nd arg = FASTQ processed output
            	# 3rd arg = Adapters FASTA file input
            	# 4th arg = Adapters min length of 20bp
            	# 5th arg = TSV report output directory

            	SeqTrim "$c_in_path/$c_in_file" "$c_out_path/$c_temp_out_file" "$adapters_fasta_input" "$adap_min_len_thr_input" "${sample_root_path}/${sample}/outputs"
            fi

            ######## Safe-to-be-modified block of code (above ^^^^) ########

            ######## DANGER ZONE! Non-modifiable block of code (below VVVV) ########

            ## ==========================================================================
            echo "Step $((a_i + 1))/${#utility_list[@]} >> ${action} is complete!"
            # Record the preprocessing impact:

            # If the action hasn't been recorded before, add it:
            if [[ -v preprocess_stats["$action"] ]]; then
    	        preprocess_stats["$action"]="0 0 0"
            fi

            IFS=' ' read -r -a action_val_list <<< "${preprocess_stats["$action"]}"
                
            # If "Before" is 0: 
            if [[ "${action_val_list[0]}" -eq 0 ]]; then
                before_action=$(cat "$c_in_path/$c_in_file" | wc -l | awk '{print $1 / 4}')
            else
                before_action="${action_val_list[0]}"
            fi

            after_action=$(cat "$c_out_path/$c_temp_out_file" | wc -l | awk '{print $1 / 4}')
            process_action=$((before_action - after_action))

            preprocess_stats["$action"]="$before_action $after_action $process_action"

            # Record the read counts before preprocessing (original Unmapped.out.mate1) and after all utilities
            if [[ "$a_i" -eq 0 ]]; then
            	before_preprocessing_reads_count="$before_action"
            fi

            if [[ "$((a_i + 1))" -eq ${#utility_list[@]} ]]; then
            	# Count the remaining reads (total)
            	total_remaining_reads_count="$after_action"
            	total_remaining_reads_count_per=$((total_remaining_reads_count * 100 / before_preprocessing_reads_count))
            	# Count the dropped reads (total)
            	total_dropped_reads_count=$((before_preprocessing_reads_count - total_remaining_reads_count))
            	total_dropped_reads_count_per=$((total_dropped_reads_count * 100 / before_preprocessing_reads_count))
            fi

            echo "Following '${action}', this is how the number of reads changed:"
            echo "Before = $before_action ; After (Surviving) = $after_action ; Filtered out (Dropped) = $process_action"
            echo ""

            # When reaching the last step (action), the algorithm will rename the last temporary file to:
            # 'sample_processed.fastq'
            if [[ "$((a_i + 1))" -eq ${#utility_list[@]} ]]; then
            	c_processed_file="${c_file_base_original}_proccessed.${c_file_ext}"
            	mv "$c_out_path/$c_temp_out_file" "$c_out_path/$c_processed_file"

                c_processed_files+=("$c_processed_file")

				c_temp_out_file="$c_processed_file"

				## ==========================================================================
				# If enabled by user input:
				# Move the Preprocessed output in the 'outputs' directory
				if [[ "$preprocessing_processed_output" == true ]]; then
					sleep 1
					unmapped_dir_star_output="${sample_root_path}/${sample}/outputs"
					mv "${c_out_path}/${c_processed_file}" "${sample_root_path}/${sample}/outputs"
				fi
				## ==========================================================================

            else
                # If the current cleaning step is not the last one, 
                # add the temporary output to the list of temporary files
                local c_temp_files+=("${c_out_path}/${c_temp_out_file}")     
            fi

            ## ==========================================================================
            # If enabled by user input: 
            # Create mid-preprocessing FastQC reports for the temporary preprocessed files:
            if [[ "$preprocessing_fastQC_reports" == true ]]; then
            	echo "Generating a FastQC report ($((a_i + 1))/${#utility_list[@]}) for '$c_temp_out_file' ..."
	            mkdir -p "${sample_root_path}/${sample}/outputs/Preprocessed_fastQC_reports"
	            fastqc -o "${sample_root_path}/${sample}/outputs/Preprocessed_fastQC_reports" -t 2 "$c_out_path/$c_temp_out_file"
            fi
            ## ==========================================================================

        done

        local p_counter=$((p_counter + 1))

        ## ==========================================================================
        # If enabled by user input: 
        # Remove the temporary preprocessed files (if enabled)
        if [[ "$preprocessing_delete_intermediates" == true ]]; then
            if [[ "${#c_temp_files[@]}" -gt 0 ]]; then
                echo "* Cleaned up ${#c_temp_files[@]} temporary preprocessed file(s):"
                for c_temp_file in "${c_temp_files[@]}"; do
                    rm -f "$c_temp_file"
                    echo "  * $(basename "${c_temp_file}")"
                done
            fi
        fi
        ## ==========================================================================

        echo ""
        echo "Preprocessing >>"
        echo "  Successfully preprocessed the Unmapped FASTQ '${c_file}' --> ${#utility_list[@]} preprocessing step(s) --> '${c_processed_file}'"
        echo "  Progress: ${p_counter}/${#c_files[@]} sample(s) preprocessed!" 
        echo ""
        echo "=========== Preprocessing of 'Unmapped.out.mate1' [Primary STAR, S0_G0] (Preprocessing.tsv) ==========="
        echo ""
        echo "------- Summary -------"
        echo "Sample: ${sample_fastq}"
        echo "Input:  '${c_file}' >>> ${before_preprocessing_reads_count} reads"
        echo "  -- Following ${#utility_list[@]} utilities, ${total_dropped_reads_count} reads (${total_dropped_reads_count_per}%) were dropped (filtered) -- "
        echo "Output: '${c_processed_file}' >>> ${total_remaining_reads_count} reads (${total_remaining_reads_count_per}%)"
        echo "Total utilities: ${#preprocess_stats[@]}"
        
	    if [[ "$preprocessing_delete_intermediates" == true ]]; then
	    	echo "* ${#c_temp_files[@]} preprocessing intermediate [temporary] files were removed"
	    fi

	    if [[ "$preprocessing_fastQC_reports" == true ]]; then
	    	echo "* ${#utility_list[@]} preprocessing FastQC reports were generated"
	    fi

	    if [[ "$preprocessing_processed_output" == true ]]; then
	    	echo "* Preprocessing output was saved to the 'outputs' directory"
	    fi
        echo ""
        echo "------- In-depth analysis of executed utilities -------"

        preprocessing_tsv="${sample_root_path}/${sample}/outputs/Preprocessing.tsv"
    	         #1     #2       #3      #4     #5       #6             #7                #8
    	echo -e "Order\tUtility\tBefore\tAfter\tDropped\tAfter_percent\tFiltered_percent\tFilter" > "$preprocessing_tsv"

        action_count=0
        for action_key in "${utility_list[@]}"; do

            action_count=$((action_count + 1))
            
            IFS=' ' read -r -a action_val_list <<< "${preprocess_stats["$action_key"]}"

            if [[ "$action_key" == "FastP" ]]; then
            	filter="Default parameters - except for '-L' and '-Q' that were specified"
            elif [[ "$action_key" == "Trimmomatic" ]]; then
            	filter="Sliding Window Size of ${sliding_window_size} and Minimum Quality Threshold of ${min_quality_threshold}"
            elif [[ "$action_key" == "3p_Repeats" ]]; then
                filter="Relative Minimum 3'-repeats Threshold of ${filter_3p_repeats_thr_per}%"
            elif [[ "$action_key" == "N_Content" ]]; then
                filter="Relative Minimum N-Content Threshold of ${filter_seqs_by_N_thr_per}%"
            elif [[ "$action_key" == "MinLength" ]]; then
                filter="Min Length Threshold of ${filter_min_length_thr} bases"
           	elif [[ "$action_key" == *"Bowtie2"* ]]; then
           		IFS='-' read -r -a action_sub_keys <<< "$action_key"
           		local contamination_seq_name="${action_sub_keys[1]}"
           		filter="Aligning reads to the sequence '$contamination_seq_name'"
           	elif [[ "$action_key" == *"LowComplexity"* ]]; then
	    		IFS='-' read -r -a action_sub_keys <<< "$action_key"
	    		local low_comp_id="${action_sub_keys[1]}"
	    		local low_comp_region="${low_comp_regions["$low_comp_id"]}"
	    		filter="Reads containing '$low_comp_region' pattern/region"
	    	elif [[ "$action_key" == *"SeqTrim"* ]]; then
	    		filter="Min Read Length of ${adap_min_len_thr_input} bases after trimming; ${adapters_fasta_count} adapters detected"
	    	fi

	    	preprocess_filters["$action_key"]="$filter"

    	             #1               #2             #3                     #4                     #5                     #6                                                  #7                                                  #8
            echo -e "${action_count}\t${action_key}\t${action_val_list[0]}\t${action_val_list[1]}\t${action_val_list[2]}\t$((action_val_list[1] * 100 / action_val_list[0]))\t$((action_val_list[2] * 100 / action_val_list[0]))\t${filter}" >> "$preprocessing_tsv"

            echo "(${action_count}) ${action_key}:"
            echo "  ## Filter: ${filter}"
            echo ""

            echo "  Before (Input)     = ${action_val_list[0]}"
            echo "  After (Surviving)  = ${action_val_list[1]} ($((action_val_list[1] * 100 / action_val_list[0]))%)  -->  ${c_file_base_original}_${action_key}.${c_file_ext}" 
            echo "  Filtered (Dropped) = ${action_val_list[2]} ($((action_val_list[2] * 100 / action_val_list[0]))%)"
            echo ""

            if [[ "${action_val_list[1]}" -eq 0 ]]; then
            	echo "* Notice! After ($action_count) '$action_key', the number of reads has reached 0."
            	echo "  Preprocessing will be stop at this point - and CURATE will proceed to sample processing and analysis."
            	next_instructions="Finish_State"
            fi

        done
        echo "==================================================================="
        echo ""

    done

}

STAR_GenomeIndex_And_Align() {

    # Go to the current genome directory and ensure that the sub-directories exist
    cd "${sample_root_path}/${sample}/${assembly_ID}"
    mkdir -p "fastQC" "Unmapped_seqs"

    # Genome version: 
    genome="$assembly_ID"
	next_genome="S${state}_G$((genome_version + 1))"

    # Current STAR Type:
    # 0 --> Primary ; 1 --> Consecutive

    if [[ "$genome" == "S0_G0" ]]; then
        STAR_runtype=0
        STAR_runtype_descp="Primary"
    else
        STAR_runtype=1
        STAR_runtype_descp="Consecutive"
    fi

    # Genome directory and relevant file names for STAR Genome Indexing:
    genome_fasta=("$fasta_input" "${organism_reference_underscore}_${genome}.fasta")
    genome_gff3=("$gff3_input" "${organism_reference_underscore}_${genome}.gff3")

    # fastqc's destination directory - where a copy will be saved:
    # -> The fastqc_data.txt should be saved in the same genome version
    # -> However, Unmapped.out.mate1 should be saved in the next genome version
    
    # STAR Align output file name:
    if [[ "$genome" != "S0_G0" ]]; then
    	unmapped_fastq_star_input="$unmapped_fastq_star_output"
    fi

    # STAR Parameters:
    # (Primary ; Consecutive)
    # Primary --> Parameters that will be used in the very first STAR run 
    # Consecutive --> Parameters that will be used 
    #star_genome_dirs=("../../inputs" "Genome")
    star_genome_fasta_dirs=("$set_original_genome_fasta_path" "Genome")
    star_genome_gff3_dirs=("$set_original_genome_gff3_path" "Genome")

    star_align_fastq_files=("$sample_fastq" "$unmapped_fastq_star_input")
    #star_align_fastq_dirs=("../../inputs" "raw_data")
    star_align_fastq_dirs=("$set_original_fastqs_path" "raw_data")

    # sjdbOverhang is automatically determined by the most frequent read
    STAR_sjdbOverhang=$((most_freq_read_len - 1))

    # Next Genome's raw directory:
	unmapped_dir_star_input="../${next_genome}/raw_data"

    #### CODE BELOW ####

    ## STAR Files-exist Checkpoint:
    ## Ensure that all STAR-required files exist (works across different genome versions)
    echo "Checking that all required STAR input files exist and are located where expected..."
    missing_star_input_files=0

    # STAR Indexing (.FASTA) and (.GFF3):
    if [[ ! -f "${star_genome_fasta_dirs[$STAR_runtype]}/${genome_fasta[$STAR_runtype]}" ]]; then
    	echo "* ${genome_fasta[$STAR_runtype]} is a required input for STAR Indexing and is missing from the path: '${star_genome_fasta_dirs[$STAR_runtype]}'"
    	((missing_star_input_files++))
    fi

    if [[ ! -f "${star_genome_gff3_dirs[$STAR_runtype]}/${genome_gff3[$STAR_runtype]}" ]]; then
    	echo "* ${genome_gff3[$STAR_runtype]} is a required input for STAR Indexing and is missing from the path: '${star_genome_gff3_dirs[$STAR_runtype]}'"
    	((missing_star_input_files++))
    fi

    # STAR Align (.FASTQ) or (.mate1)
    if [[ ! -f "${star_align_fastq_dirs[$STAR_runtype]}/${star_align_fastq_files[$STAR_runtype]}" ]]; then
    	echo "* ${star_align_fastq_files[$STAR_runtype]} is a required input for STAR Indexing and is missing from the path: '${star_align_fastq_dirs[$STAR_runtype]}'"
    	((missing_star_input_files++))
    fi

    if [[ "$missing_star_input_files" -eq 0 ]]; then
    	echo "Success! All files were found! >> Proceeding to run STAR ..."
    else
    	echo "Error >> ${missing_star_input_files} file(s) are missing! (As described in the details above ^^)"
    	echo "Please make sure all inputs are in-place and then try running again."
    	echo "To avoid any further errors, the job will be brought to a halt."
    	exit 1
    fi

    ### Decision Tree of STAR-allocated Resources:

	## 1) Retrieve the basic values for STAR Indexing

	# Estimated reference genome length (~ file size; it's an overestimation.)
	# Every nucleotide ~ 1byte; Every header ~ 1kb, Newline ~ 1byte
	estimated_reference_genome_len=$(wc -c < "${star_genome_fasta_dirs[$STAR_runtype]}/${genome_fasta[$STAR_runtype]}")
	# original_seq_count=$(grep -c "^>" "${star_genome_fasta_dirs[$STAR_runtype]}/${genome_fasta[$STAR_runtype]}")

	# Memory limit in bytes (with 5% safety buffer)
	max_RAM_bytes=$(( STAR_Index_max_RAM_GB * 1024 * 1024 * 1024 * STAR_Index_RAM_limit_percent / 100 ))

	# Adjustable number of bases of SA:
	# Based on the genome size 
	STAR_genomeSAindexNbases=$(awk -v len="$estimated_reference_genome_len" 'BEGIN {
	    log2 = log(len) / log(2);
	    n = int(log2 / 2 - 1);
	    if (n > 14) n = 14;
	    print n}')

	# Adjustable number of bits:
	# Based on:
	# - Genome size (len)
	# - Number of scaffolds (n)
	STAR_genomeChrBinNbits=$(awk -v len="$estimated_reference_genome_len" -v n="$original_seq_count" 'BEGIN {
	    # 1. Calculate the ideal bits
	    bin_bits = int(log(len/n)/log(2));
	        
	    # 2. CAP: Never go above 18 (STAR limit)
	    if (bin_bits > 18) bin_bits = 18;
	        
	    # 3. OVERRIDE: If the whole genome is small (< 100MB), 
	    if (len < 100000000 || bin_bits < 10) {
	        bin_bits = 10;
	    }
	        
	    print bin_bits}')

	# 2) Set default values for STAR (for both Indexing and Alignment):
	STAR_limitIObufferSize_input=30000000
	STAR_limitIObufferSize_output=50000000
	STAR_genomeSAsparseD=1

    ### Check the status of STAR Indexing

    # If the primary genome indexing didn't exist until now - let CURATE know where they will be from now on.
    # This step essentially "anchors" the primary genome indexing path - and it will be remembered for all other FASTQ samples.
    # Once other samples start to be processed - CURATE will cut down their STAR-time by referencing to the existing Genome Indexing path.

    skip_star_indexing_export=true

    if [[ "$STAR_runtype" -eq 0 ]]; then
		if [[ "$import_primary_indexed_genome_dir" == "[None]" ]]; then
			skip_star_indexing_files_check=false
			if [[ "$export_primary_indexed_genome_dir" == "[None]" ]]; then
				import_primary_indexed_genome_dir="${sample_root_path}/${sample}/${genome}/Genome/"
			else
				import_primary_indexed_genome_dir="$export_primary_indexed_genome_dir"
				export_primary_indexed_genome_dir="[None]"
				skip_star_indexing_export=false
			fi
			
			STAR_genomeDir="$import_primary_indexed_genome_dir"
		else
			skip_star_indexing_files_check=true
			STAR_genomeDir="$import_primary_indexed_genome_dir"
		fi

	    genome_seq_count="$original_seq_count"	
	    genome_annot_count="$original_annot_count"
	    unique_genome_annot_count="$unique_original_annot_count"

	else
		STAR_genomeDir="${sample_root_path}/${sample}/${genome}/Genome/"
		skip_star_indexing_files_check=false

		mapfile -t genome_annot_list < <(awk '$0 !~ /^#/ {print $1}' "${star_genome_gff3_dirs[$STAR_runtype]}/${genome_gff3[$STAR_runtype]}" | sort -V)
		mapfile -t unique_genome_annot_list < <(printf "%s\n" "${genome_annot_list[@]}" | uniq)

	    genome_seq_count=$(grep -c ">" "${star_genome_fasta_dirs[$STAR_runtype]}/${genome_fasta[$STAR_runtype]}")
	    genome_annot_count="${#genome_annot_list[@]}"
	    unique_genome_annot_count="${#unique_genome_annot_list[@]}"

	fi

	# By default, consider STAR's computational resources as unlimited
	limited_STAR_resources=false

    # Announce that STAR starts:

    echo ""
    echo "============================= STAR Indexing and Alignment ============================="
    echo "Current sample: ${sample_fastq}"
    echo "Genome version: ${genome}"
    if [[ "$STAR_runtype" -eq 0 ]]; then
        echo "Type: Primary STAR Run"
    else
        echo "Type: Consecutive STAR Run(s)"
    fi
    echo ""
	echo "Allocated Resources for the Job:"
	echo "  ${STAR_Index_max_RAM_GB} GB for STAR Indexing"
	echo "  ${STAR_Index_runThreadN} / ${STAR_Align_runThreadN} threads for STAR Indexing / Alignment+samtools, respectively."
	echo ""

	# IF Genome > 1GB (Genome is big):
	if [[ "$estimated_reference_genome_len" -gt 1000000000 ]]; then
	    if [[ "$STAR_Index_max_RAM_GB" -ge 32 ]]; then
	        limited_STAR_resources=true
	        STAR_genomeSAsparseD=2
	        echo "Resource Status >> Your job's resources are limited, and therefore, one or more parameters in STAR will be adjusted."

	    elif [[ "$STAR_Index_max_RAM_GB" -eq 16 ]]; then
	        limited_STAR_resources=true
	        STAR_genomeSAindexNbases=12
	        STAR_genomeSAsparseD=3
	        STAR_limitIObufferSize_input=10000000
	        STAR_limitIObufferSize_output=10000000
	        if [[ "$STAR_Index_runThreadN" -gt 2 ]]; then
	            STAR_Index_runThreadN=2
	        fi
	        echo "Resource Status >> Your job's resources are limited, and therefore, one or more parameters in STAR will be adjusted."
	        
	    else
	        echo "CURATE >> ERROR! STAR was brought to a halt because large genomes (>1GB), require at least 16GB of RAM."
	        exit 1
	    fi
	fi
	
	if [[ "$limited_STAR_resources" == false ]]; then
	    echo "Resource Status >> These resources should be sufficient for STAR to run."
	fi

	echo ""
	echo "== Genome #${genome} (Reference) Stats =="
	echo "Estimated genome length: ${estimated_reference_genome_len} bp"
	echo "FASTA: ${genome_seq_count} accessions (sequences)"
	echo "GFF3:"
	echo " * ${genome_annot_count} total accessions (annotations)"
	echo " * ${unique_genome_annot_count} unique accessions (annotations)"

    if [[ "$skip_star_indexing_files_check" == false ]]; then

    	echo ""
	    echo "== STAR Genome Indexing =="
	    echo "Genome Inputs:"
	    echo "  FASTA: ${genome_fasta[$STAR_runtype]}"
	    echo "  GFF3:  ${genome_gff3[$STAR_runtype]}"
	    echo ""

	    if [[ "$skip_star_indexing_files_check" == false ]]; then
	    	echo "* Genome #${genome_version} has MISSING genome indexed files! They will be generated from scratch."
	    	
	    	if [[ "$skip_star_indexing_export" == false ]]; then
	    		echo "  >> Generating & exporting indexed files to: '${STAR_genomeDir}'"
	    	else
	    		echo "  >> Generating & importing indexed files from: '${STAR_genomeDir}'"
	    	fi
		fi

		echo ""
		echo "Indexing Parameters:"
		echo "--genomeSAsparseD $STAR_genomeSAsparseD"
	    echo "--genomeSAindexNbases $STAR_genomeSAindexNbases"
	    echo "--genomeChrBinNbits $STAR_genomeChrBinNbits"
	    echo ""
		echo "Processing Power:"
	    echo "--limitIObufferSize $STAR_limitIObufferSize_input $STAR_limitIObufferSize_output"
	    echo "--limitGenomeGenerateRAM $max_RAM_bytes (Memory limit is set to ${STAR_Index_RAM_limit_percent}% as a safety measure.)"
		echo "--runThreadN $STAR_Index_runThreadN"
	else
		echo ""
		echo "* Genome #${genome} is already indexed! CURATE will proceed directly to STAR Align."
		echo "  >> Importing indexed files from: '${STAR_genomeDir}'"
    fi

    echo ""
    echo "== STAR Alignment =="
    echo "FASTQ Input: ${star_align_fastq_files[$STAR_runtype]}"
    echo "Indexed genome: '$STAR_genomeDir'"
    echo ""
    echo "Mapping Parameters:"
    echo "--sjdbOverhang ${STAR_sjdbOverhang}"
    echo " ^^ Based on the sample's most frequent read length: ${most_freq_read_len} bp; appears in ${counts_most_freq_read_len}/${sample_original_total_fastq_reads} (${percentage_of_most_freq_read_len}%) total reads"
    echo ""
    echo "--outFilterMismatchNoverLmax ${STAR_outFilterMismatchNoverLmax[$STAR_runtype]}"
    echo "--outFilterMultimapNmax ${STAR_outFilterMultimapNmax[$STAR_runtype]}"
    echo "--outFilterMatchNminOverLread ${STAR_outFilterMatchNminOverLread[$STAR_runtype]}"
    echo "--outFilterMatchNmin ${STAR_outFilterMatchNmin[$STAR_runtype]}"
    echo "--outFilterScoreMinOverLread ${STAR_outFilterScoreMinOverLread[$STAR_runtype]}"
    echo ""
	echo "Processing Power:"
    echo "--limitIObufferSize $STAR_limitIObufferSize_input $STAR_limitIObufferSize_output"
	echo "--runThreadN $STAR_Align_runThreadN"
    echo "==============================================================================================="
    echo ""

    ### ==========
    ### Step 1/3 >> STAR GenomeIndexGenerate
    ### ==========

    # Breaking down the parameters:
    # --runMode: The mode to run STAR in (genomeGenerate).
    # --genomeFastaFiles: The path to the FASTA file(s) for the genome.
    # --sjdbGTFfile: The path to the GTF file for the genome.
    # --genomeDir: Directory to store the index files.
    # --sjdbOverhang: The length of the genomic sequence around the annotated junction to be used in constructing the splice junctions database.
    # --runThreadN: The number of threads to use for genome generation.

    ## For small genome tests, remember to use "--genomeSAindexNbases 11" or lower, 
    # instead of "--genomeSAindexNbases 14"!! 14 is reserved for LARGE genomes only!

    ### NEW VERSION:
    if [[ "$skip_star_indexing_files_check" == false ]]; then
	   	echo "Step 1/3 >> Running STAR Genome Indexing for Genome #${genome}... (It may take a while...)"
	   	if [[ "$STAR_runtype" -eq 0 ]]; then
			echo "Type: Primary STAR Run"
		else
			echo "Type: Consecutive STAR Run"
		fi

		STAR --runMode genomeGenerate \
		--genomeDir "$STAR_genomeDir" \
		--genomeFastaFiles "${star_genome_fasta_dirs[$STAR_runtype]}/${genome_fasta[$STAR_runtype]}" \
		--genomeSAsparseD "$STAR_genomeSAsparseD" \
		--genomeSAindexNbases "$STAR_genomeSAindexNbases" \
		--genomeChrBinNbits "$STAR_genomeChrBinNbits" \
		--limitIObufferSize "$STAR_limitIObufferSize_input" "$STAR_limitIObufferSize_output" \
		--limitGenomeGenerateRAM "$max_RAM_bytes" \
		--runThreadN "$STAR_Index_runThreadN"

   	 	# Check if indexing was successful by looking if the critical files
    	# are generated when a STAR genome indexing finishes:
    	# The "Log.out" shouldn't have any errors in a successful run (checks if the string is empty with "-z"):

    	# SAFE CHECK that ensures that the STAR-generated indexing files were indeed made!

	    check_indexing_err=$(grep -i "error" "$STAR_genomeDir/Log.out")

	    # Check that there are no errors (in Log.out) (empty string) and that all important STAR-Genome Indexing files were generated
	    if [[ -z "$check_indexing_err" && -f "$STAR_genomeDir/SA" && -f "$STAR_genomeDir/Genome" && -f "$STAR_genomeDir/SAindex" ]]; then
	        echo "Step 1/3 >> STAR Genome Indexing has ran successfully! Moving on to STAR Align ..."
	    else
	        echo "Step 1/3 >> STAR Genome Indexing has failed! Please refer to the logs for more details."
	        exit 1
	    fi

    else
	    echo "Step 1/3 >> Excellent! CURATE just got a performance boost because it found the previously indexed genome files for Genome #${genome}."
	    echo "Pre-indexed genome directory: '${import_primary_indexed_genome_dir}'"
	   	echo "Proceeding to run STAR Align..."
    fi

    ### ==========
    ### Step 2/3 >> STAR Align 
    ### ==========

    echo ""
    echo "Step 2/3 >> Running STAR Align - '${star_align_fastq_files[$STAR_runtype]}' will be aligned against Genome #${genome}..."

    ## Important parameters to consider:

    ## Default parameters:
    #--runMode alignReads (default, already set by STAR)
    #--runThreadN 1 --> (default, but it's best to use runThreadN 12)
    #--outFilterMismatchNoverLmax 0.3 (default, which allows more mismatches - up to 30%)

    ## Mandatory parameters:
    #--readFilesIn --> The input FASTq files (Unmapped.out.mate1)
    #--genomeDir --> The input genome that was indexed by STAR indexing
    #--outFileNamePrefix --> The output STAR align BAM file (which is the alignment file)
    #-outReadsUnmapped Fastx --> The output Unmapped.out.mate1 (FASTQ), which will be used for FastQC analysis
    #-outSAMtype BAM SortedByCoordinate --> Produces a sorted BAM file by genomic coordinates
    # (so that we don't need to use samtools sort the BAM file) 

    ## Optional parameters, but should be used under special CAUTION!
    #--quantMode GeneCounts --> Adds extra gene counting stats that overlap genes based on the provided GTF annotation
    #               It produces ReadsPerGene.out.tab, but doesn't impact how the reads are aligned.
    #
    #--sjdbOverhang --> ([Genome length) - 1), which is already used in Genome Indexing
    #           We don't need to specify sjdbOverhang again during alignment
    #--chimSegmentMin 20     -->    Shouldn't be used in this stage yet, because it could add additional layer of complexity,
    #--chimOutType Junctions -->    possibly restricting the alignment to chimeric reads only!!! This adds extra stringency,
    #                   and may reduce the number of actual mapping reads.
    #--outFilterMismatchNoverLmax 0.1 --> Up to 10 mismatches are allowed in every 100 bp reads (10%) - 
    #                     a minimum relaxation of the mismatch criteria, and allowing more potential reads to align

	STAR --runMode alignReads \
	--genomeDir "$STAR_genomeDir" \
	--readFilesIn "${star_align_fastq_dirs[$STAR_runtype]}/${star_align_fastq_files[$STAR_runtype]}" \
	--sjdbGTFfile "${star_genome_gff3_dirs[$STAR_runtype]}/${genome_gff3[$STAR_runtype]}" \
	--sjdbOverhang "$STAR_sjdbOverhang" \
	--outFilterMismatchNoverLmax "${STAR_outFilterMismatchNoverLmax[$STAR_runtype]}" \
	--outFilterMultimapNmax "${STAR_outFilterMultimapNmax[$STAR_runtype]}" \
	--outFilterMatchNminOverLread "${STAR_outFilterMatchNminOverLread[$STAR_runtype]}" \
	--outFilterMatchNmin "${STAR_outFilterMatchNmin[$STAR_runtype]}" \
	--outFilterScoreMinOverLread "${STAR_outFilterScoreMinOverLread[$STAR_runtype]}" \
	--outSAMtype BAM Unsorted \
	--outReadsUnmapped Fastx \
	--outFileNamePrefix "STAR_Align/" \
	--limitIObufferSize "$STAR_limitIObufferSize_input" "$STAR_limitIObufferSize_output" \
	--runThreadN "$STAR_Align_runThreadN"

	# Sort the BAM file using samtools (to save RAM), and then - remove the unsorted one.
	samtools sort -@ "$STAR_Align_runThreadN" -m 2G -o STAR_Align/Aligned.sortedByCoord.out.bam STAR_Align/Aligned.out.bam
	rm STAR_Align/Aligned.out.bam 

    # The "Log.final.out" shouldn't have any errors in a successful run (checks if the string is empty with "-z"):
    check_star_err=$(grep -i "error" STAR_Align/Log.out)

    # SAFE CHECK - Check that there are no errors (in Log.final.out) (empty string) and that all important STAR-Align files were generated

    if [[ -z "$check_star_err" && -f "STAR_Align/Aligned.sortedByCoord.out.bam" && -f "STAR_Align/Unmapped.out.mate1" ]]; then
        echo "Step 2/3 >> STAR Align has ran successfully! Moving on to the FastQC analysis of 'Unmapped.out.mate1'..."
    else
        echo "Step 2/3 >> STAR Align has failed! Please refer to the logs for more details."
        exit 1
    fi

    ### Clean-up the temporary de-compressed FASTQ input(s) (if applicable) (for compressed GZ inputs) 
	### during Primary STAR (S0_G0):
	
    if [[ "${#temp_decompressed_fastq_inputs[@]}" -gt 0 && "$genome" == "S0_G0" ]]; then
    	for temp_fastq_path in "${temp_decompressed_fastq_inputs[@]}"; do
    		temp_fastq=$(basename "$temp_fastq_path")

    		# Make sure that:
    		# - FASTQ sample matches to the temporary decompressed FASTQ file
    		# - Temporary decompressed FASTQ file still exists (before trying to remove it)
    		if [[ "$sample_fastq" == "$temp_fastq" && -f "$temp_fastq_path" ]]; then
    			rm "$temp_fastq_path"
    			echo "Clean-up >> The temporary de-compressed FASTQ input '${sample_fastq}' was cleaned up because it's no longer needed."
    			echo "            Original de-compression directory path: '${temp_fastq_path}'"
    			echo ""
    			break
    		fi
    	done
    fi

    ### Primary STAR Preprocessing of Unmapped.out.mate1:

    # Default unmapped file and directory parameters:
	unmapped_fastq_star_output="Unmapped.out.mate1"
	unmapped_dir_star_output="STAR_Align"   	

    if [[ "$genome" == "S0_G0" ]]; then
    	if [[ "$primary_unmapped_procedure" != "[None]" ]]; then

    		# Preprocessing outputs a file called "Unmapped.out_processed.mate1"
    		Preprocessing "STAR_Align" "STAR_Align" "$primary_unmapped_procedure" "${unmapped_fastq_star_output}"    		
    		unmapped_fastq_star_output="Unmapped_proccessed.out.mate1"

    		if [[ "$rules_of_suspected_sources" != "[None]" && "$next_instructions" != "Finish_State" ]]; then

    			# Suspected_Signal_Classifier outputs several FASTQ files that classify reads
    			# to different suspected biological sources and an "Unknown" source
    			# if there are reads that do NOT satisfy any criteria

    			Suspected_Signal_Classifier "STAR_Align/Unmapped.out.mate1" "${unmapped_dir_star_output}/${unmapped_fastq_star_output}" "${sample_root_path}/${sample}/outputs"

    			if [[ -f "${sample_root_path}/${sample}/outputs/Unmapped_suspected_Unknown.fastq" ]]; then
    				unmapped_fastq_star_output="Unmapped_suspected_Unknown.fastq"
    				unmapped_dir_star_output="${sample_root_path}/${sample}/outputs"
    			else
    				echo "* Notice! After scanning for Suspected Signals, no reads were classified as 'Unknown'."
    				echo "  These reads are required for Iterative Classification and Genome Expansion."
    				echo "  Therefore, CURATE will proceed to sample processing and analysis."
    				next_instructions="Finish_State"
    			fi

    		fi
    	fi
    fi

    ## Copy Unmapped.out.mate1 to the next-genome's directory in STAR_Align:
	mkdir -p "$unmapped_dir_star_input"

	cp "$unmapped_dir_star_output/$unmapped_fastq_star_output" "$unmapped_dir_star_input"

	echo "* Copied '$unmapped_fastq_star_output' to 'STAR_Align' directory of the next genome - '${next_genome}'"

    ### Extract mapping reads 
    # Requires:
    # samtools view -F 4 --> Excludes (-F) unmapped reads (flag 4 = unmapped)
    # -b --> Ensures the filtered output is still in BAM format (required by samtools fastq)
    #  ^^ It creates a BAM instance that contains only the MAPPED reads
    # samtools fastq --> converts BAM to FASTQ, because it requires coordinate BAMs

	samtools view -F 4 -b STAR_Align/Aligned.sortedByCoord.out.bam | samtools fastq > STAR_Align/Mapped.fastq
	echo "* Converted 'Aligned.sortedByCoord.out.bam' to 'Mapped.fastq'"

    ### ==========
    ### Step 3/3 >> FastQC 
    ### ==========

    # === For Single-end reads: ===
    # FastQC (on "Unmapped.out.mate1")

    if [[ "$next_instructions" != "Finish_State" ]]; then
	    echo "Step 3/3 >> Running FastQC on '${unmapped_fastq_star_output}' of the current Genome #${genome}..."

	    # Run FastQC on the unmapped FASTQ output of STAR Align:
	    fastqc -o "fastQC" "$unmapped_dir_star_output/$unmapped_fastq_star_output" 

	    ## FastQC tries to guess known FASTQ extensions, so that it will strip out ".fastq"
	    ## from the directory and zip file that it makes. CURATE handles this here.
	    if [[ "$unmapped_fastq_star_output" == "Unmapped_suspected_Unknown.fastq" ]]; then
	    	unmapped_fastq_star_output_prefix="Unmapped_suspected_Unknown"
	    
	    ## On the other hand, ".mate1" is not considered as a commonly used extension by FastQC,
	    ## so it's not being removed, and it is left intact: 'Unmapped.out.mate1_fastqc.zip' / 'Unmapped_proccessed.out.mate1'
	    else
	    	unmapped_fastq_star_output_prefix="$unmapped_fastq_star_output"
	    fi

	    # Decompress/unzip the FastQC report (in order to extract fastqc_data.txt later)
	    # -d states the destination directory to which the file should be unzipped (fastqc in my case)
	    unzip "fastQC/${unmapped_fastq_star_output_prefix}_fastqc.zip" -d "fastQC"

	    if [ -f "fastQC/${unmapped_fastq_star_output_prefix}_fastqc/fastqc_data.txt" ]; then
	        echo "* FastQC's run is complete!"
	    else
	        echo "* FastQC's run has failed! Please refer to the logs for more details. CURATE's job will be brought to a halt."
	        exit 1
	    fi

	    ## Copy fastqc_data.txt to the next-genome's directory in Unmapped_seqs:

	    cp "fastQC/${unmapped_fastq_star_output_prefix}_fastqc/fastqc_data.txt" "Unmapped_seqs"
	    echo "* 'fastqc_data.txt' has been extracted and copied to ${genome}'s Unmapped_seqs directory."

	    ### Retrieve the STAR Align output results (from "Log.final.out"):
	    star_log_path="STAR_Align/Log.final.out"

	    total_input_reads=$(awk -F '|' '/Number of input reads/ {gsub(/^[ \t]+/, "", $2); print $2}' "$star_log_path")
	    mapped_unique=$(awk -F '|' '/Uniquely mapped reads number/ {gsub(/^[ \t]+/, "", $2); print $2}' "$star_log_path")
	    multi_mapped=$(awk -F '|' '/Number of reads mapped to multiple loci/ {gsub(/^[ \t]+/, "", $2); print $2}' "$star_log_path")
	    mapped_too_many_loci=$(awk -F '|' '/Number of reads mapped to too many loci/ {gsub(/^[ \t]+/, "", $2); print $2}' "$star_log_path")
	    total_mapped_reads=$((mapped_unique + multi_mapped + mapped_too_many_loci))

	    unmapped_too_many_mis=$(awk -F '|' '/Number of reads unmapped: too many mismatches/ {gsub(/^[ \t]+/, "", $2); print $2}' "$star_log_path")
	    unmapped_too_short=$(awk -F '|' '/Number of reads unmapped: too short/ {gsub(/^[ \t]+/, "", $2); print $2}' "$star_log_path")
	    unmapped_other=$(awk -F '|' '/Number of reads unmapped: other/ {gsub(/^[ \t]+/, "", $2); print $2}' "$star_log_path")
	    total_unmapped_reads=$((unmapped_too_many_mis + unmapped_too_short + unmapped_other))
	    
	    # Update the mapping results:
	                                #1        #2                    #3                               #4                                #5                  #6                           #7                    #8                   #9                    #10              #11             #12                     #13                     #14                   #15                      #16
		mapping_results["$genome"]="${genome} ${STAR_runtype_descp} ${organism_reference_underscore} ${estimated_reference_genome_len} ${genome_seq_count} ${unique_genome_annot_count} ${genome_annot_count} ${total_input_reads} ${total_mapped_reads} ${mapped_unique} ${multi_mapped} ${mapped_too_many_loci} ${total_unmapped_reads} ${unmapped_too_short} ${unmapped_too_many_mis} ${unmapped_other}"

	    # Notify that STAR is complete
	    echo "Success! STAR Genome Indexing and Aligning for Genome #${genome} is complete!"
	    echo "The results will be reflected in 'mapping_results.tsv' in the 'outputs' directory."
	    echo "Moving on to analyze its unmapped sequences and reconstruct Genome #${next_genome}..."
	    echo ""

	else
		echo "Step 3/3 >> Skipping FastQC because the Preprocessed output contains no reads..."
	fi
}

Classification_And_GenomeExpansion() {
    # This function takes the FastQC data file (fastqc_data.txt) as input,
    # and finds the best hits for overrepresented sequences using BLASTn.
    # How does it work?
    # The awk command extracts all lines between the ">>Overrepresented sequences" and ">>END_MODULE" markers from fastqc_data.txt.
    # It processes each line (representing an overrepresented sequence) one by one.
    # For each sequence, it will:
    # - Extract the sequence and its description.
    # - Create a temporary FASTA file (temp_query.fasta) for the sequence (query).
    # - Execute BLASTn using this FASTA file (query) against the core_nt database (reference), saving the results in a temporary BLAST output file (temp_blast.out).
    # - Parse the BLAST output to find the best hit (Homo sapiens are prioritized) and appends the result to Overrepresented_seqs.tsv.

    ### ==================================================================
    ### Step 1's Variables (Overrepresented sequences extraction)
    ### ==================================================================
    candidate_seqs=() #<-- An array to store temporary candidate sequences
    query_seqs=()
    candidate_seq_counts=()
    candidate_seq_ids=()
    blast_files=()

	unset candidate_to_counts
	declare -A candidate_to_counts

	copy_last_assembly_essentials=()

    ### ==================================================================
	### Step 2's Variables (BLAST runs)
    ### ==================================================================
	temp_query_file="Unmapped_seqs/temp_query.fasta"
	temp_blast_file="Unmapped_seqs/temp_blast.out"

    current_classified_rep_seqs=() #<-- A counter that will count how many overrepresented sequences had at least one hit
    current_unclassified_rep_seqs=()

    ### ==================================================================
    ### Step 3's Variables (Hits filtering)
    ### ==================================================================
	current_explained_rep_seqs=()
    current_unexplained_rep_seqs=()
	current_failed_rep_seqs=()

    subject_acc_ids_tmp=()
    subject_titles=()
   
    unset seqs_to_accs
    declare -A seqs_to_accs

    ### ==================================================================
    ### Step 4's Variables (FASTA sequences extracitons)
    ### ==================================================================
    requested_subject_acc_ids=()
    retrieved_subject_acc_ids=() #< -- A counter that will track the number of retrieved original sequences (one per each overrepresented sequence)
    unretrieved_subject_acc_ids=()
    original_seq_lengths=()
    overrep_seqs_per_assembly=()
    unique_overrep_seqs_per_assembly=()
    current_incorp_seqs=()
    current_unincorp_seqs=()

    ### ==================================================================
    ### CGE Checkpoint - Tracks, monitors and controls the progress of the function
    CGE_checkpoint=0
    ### ==================================================================

    ### General Parameters:

    old_assembly="$assembly_ID"
    
    # Go to the current genome directory
    cd "${sample_root_path}/${sample}/${old_assembly}"

    if [[ "$old_assembly" == *"G"* ]]; then

    	new_assembly="S${state}_G$((genome_version + 1))"
    	new_assembly_fasta="${organism_reference_underscore}_${new_assembly}.fasta"
    	new_assembly_gff3="${organism_reference_underscore}_${new_assembly}.gff3"

        if [[ "$genome_version" -eq 0 ]]; then
            # Old GFF3 directories and files:
            old_assembly_gff3="$gff3_input"
            path_to_old_gff3="$set_original_genome_gff3_path/$old_assembly_gff3"

            # Automatically detect the Assembly Type and Genome Build of the original genome:
            # It is accomplished by extracting the metadata about the genome from the very first sequence.
            # (which will be used for genome expansion);
            # Assembly type --> e.g., "dna_sm"
            # Genome build --> e.g., "GRCh38" (supports multiple genome build patterns)
            #   For mouse, "GRCm39", for instance
            assembly_type=$(head -1 "$path_to_old_gff3" | grep -o "dna_[a-z]*")
            genome_build=$(head -1 "$path_to_old_gff3" | grep -o -E "GRCh[0-9]+|GRCm[0-9]+|WBcel[0-9]+|Rnor_[0-9.]+|GCF_[0-9.]+|GCA_[0-9.]+")

        else
            old_assembly_gff3="${organism_reference_underscore}_${old_assembly}.gff3"
            path_to_old_gff3="../$old_assembly/Genome/$old_assembly_gff3"
        fi

    else
    	new_assembly="$assembly_ID"
    fi

   	# If the BLAST type is BLASTn, set the hit type to "Nucleotide"
	if [[ "$new_assembly" == *"G"* ]]; then
		hit_type="Nucleotide"
		esearch_db="nucleotide" #Used for Step 4 (to retrieve the original FASTA sequence)
	# Otherwise, if it's BLASTx - it should be "Protein"
	else
		hit_type="Protein"
		esearch_db="protein" #Used for Step 4 (to retrieve the original FASTA sequence)
	fi


    #### CODE BELOW ####

    echo "================================ Running Classification & Genome Expansion ================================"
    echo "Current sample: ${sample_fastq}"
    echo ""

    ## Assembly stats
    echo "------- Assembly Stats -------"
    echo "State (Current): #${state}"

	if [[ "$new_assembly" != "S0_G0" ]]; then
    	echo "Previous assembly (Current): ${old_assembly}"
	fi
    
    echo "New assembly: ${new_assembly}"
    
    if [[ "$new_assembly" == *"G"* ]]; then
    	echo "^^ Overrepresented sequences will be queued for both biological classification (via ${blast_type}) and genome expansion."
    else
    	echo "^^ Overrepresented sequences will be queued for biological classification only."
    fi

    echo ""
    echo "Planned termination at: State #${final_state}*"
    echo "* This is the final endpoint in which CURATE is expected to stop running."
    echo "  However, it may change depending on the nature of classification and/or genome expansion."
    echo ""

    ## BLAST Job Details
    echo "------- BLAST Job Details -------"
    echo "BLAST type: ${blast_type}"
    
    if [[ "$organism_reference_underscore" == "All" ]]; then
    	echo "Organism reference: ${organism_reference_underscore} >> Non-organism specific search"
    else
    	echo "Organism reference: ${organism_reference_underscore} (${taxid_reference}) >> Organism-specific search"
    fi

    echo "Database: ${blast_db} (${hit_type})"
    echo ""

    ## BLAST Hit Classification attempts description:
    echo "------- BLAST Hit Classification Attempt(s) -------"
	assigned_classification_attempts="${#min_identity_relaxed_filter[@]}"
	echo "Classification attempt(s): ${assigned_classification_attempts}"
	echo "It has the following minimum thresholds to filter the hits:"
	echo ""
	echo "Attempt No.  Identity%  Query Coverage%"
	for attempt_index in "${!min_identity_relaxed_filter[@]}"; do
		attempt_count=$((attempt_index + 1))
		echo "${attempt_count}.  ${min_identity_relaxed_filter[$attempt_index]}  ${min_query_coverage_relaxed_filter[$attempt_index]}"
	done

    echo "==========================================================================================================="
    echo ""

    ### ============
    ## Step 1/4 >> Extract sequences to temporary FASTA files
    ### ============

    if [[ "$old_assembly" == *"G"* ]] || [[ "$last_assemblyID" == *"G"* && "$old_assembly" != *"G"* ]]; then

		last_assembly_state=${last_assemblyID%%_*}
		last_assembly_state=${last_assembly_state#S}

		old_assembly_state=${old_assembly%%_*} # Remove all characters from "_" onwards
		old_assembly_state=${old_assembly_state#S} # Remove all characters from "S" backwards

		diff_assembly_states=$((old_assembly_state - last_assembly_state))

		# Make sure that:
		# - Difference between two consecutive assemblies is at least one state
		# - The previous assembly is genome-based
		if [[ "$diff_assembly_states" -ge 1 && "$last_assemblyID" == *"G"* ]]; then

	    	## For current assemblies that are genome-based >>
	    	# - Copy "fastqc_data.txt" from the last genome based-assembly
	    	# - Copy "Unmapped.out.mate1" (or its derivative) from the last genome based-assembly

	    	## For current assemblies that are protein-based >> 
	    	# - Copy "fastqc_data.txt" from the last genome based-assembly

	    	copy_last_assembly_essentials=("../${last_genome_assemblyID}/fastQC/${unmapped_fastq_star_output_prefix}_fastqc/fastqc_data.txt")
	    	destination_dirs_for_essentials=("Unmapped_seqs/")

	    	# Check that the old assembly is associated with a previous state (current state - previous state >= 1)
	    	if [[ "$old_assembly" == *"G"* ]]; then
	    		# Unmapped_suspected_Unknown.fastq is saved at the outputs folder
	    		if [[ "$unmapped_fastq_star_output" == "Unmapped_suspected_Unknown.fastq" ]]; then
	    			copy_last_assembly_essentials+=("${unmapped_dir_star_output}/${unmapped_fastq_star_output}")
	    		# Other Unmapped.out.mate1 / Unmapped_processed.out.mate1 files are saved in the local "STAR_Align" directory
	    		else
	    			copy_last_assembly_essentials+=("../${last_genome_assemblyID}/STAR_Align/${unmapped_fastq_star_output}")
	    		fi
	    		destination_dirs_for_essentials+=("../${new_assembly}/raw_data/")
	    	fi

	    	echo "* CURATE will try to handle ${#copy_last_assembly_essentials[@]} missing file(s) and copy them to the following destinations:"

	    	missing_files=0

	    	for missing_i in "${!copy_last_assembly_essentials[@]}"; do
	    		missing_file=$(basename "${copy_last_assembly_essentials[$missing_i]}")
	    		echo "  ($((missing_i + 1))) ${missing_file}"
	    		echo "    Origin path: '${copy_last_assembly_essentials[$missing_i]}'"
	    		echo "    Destination: '${destination_dirs_for_essentials[$missing_i]}'"

	    		if [[ -f "${copy_last_assembly_essentials[$missing_i]}" ]]; then
	    			mkdir -p "${destination_dirs_for_essentials[$missing_i]}"
	    			cp "${copy_last_assembly_essentials[$missing_i]}" "${destination_dirs_for_essentials[$missing_i]}"
	    			echo "    * Done! Successfully copied '$missing_file' to '${destination_dirs_for_essentials[$missing_i]}'"
	    		else
	    			missing_files=$((missing_files + 1))
	    			echo "    * Error! Last Genome #${last_genome_assemblyID} doesn't have a valid file at '${copy_last_assembly_essentials[$missing_i]}'"
	    		fi
	    	done

	    	if [[ "$missing_files" -gt 0 ]]; then
	    		echo "  ^^ CURATE cannot proceed without the forementioned file(s)."
	    		echo "     Therefore, the job will be safely brought to a halt in order to avoid further errors."
	    		exit 1
	    	else
	    		echo "* Success! Proceeding to read the overrepresented sequences ..."
	    		echo ""
	    	fi

		fi

    	# Make sure that "fastqc_data.txt" exists before trying to read it.
    	# If it doesn't, stop the pipeline and report the error.
    	if [[ ! -f "Unmapped_seqs/fastqc_data.txt" ]]; then
    		echo "CURATE >> ERROR! Couldn't find 'fastqc_data.txt' in the Unmapped_seqs directory of ${old_assembly}."
    		echo "          CURATE needs it in order to execute the Classification and Genome Expansion step."
    		echo "          Please make sure it exists, and then try running CURATE again."
    		exit 1
    	fi

    	echo "Step 1/4 >> Reading the overrepresented sequences of '${old_assembly}' from 'fastqc_data.txt'..."

    	duplicate_overrep_seq_count=0

        while read -r line; do
            # Extract sequence (assuming it's the first field)
            seq=$(echo "$line" | cut -f1)
            count=$(echo "$line" | cut -f2)

            # Debugging: Check if sequence is extracted correctly
            if [[ -z "$seq" ]]; then
                echo "Error >> Sequence '${seq}' couldn't be read/extracted correctly from the 'fastqc_data.txt'."
                echo "         Please try checking that the file is not corrupted and that the FastQC format remains unchanged. Then try running again."
            else

                ### Check for overrepresented sequence duplicates - If the record exists, skip it!

              	# (1) For representative record duplicates:
                if [[ -v all_rep_overrep_seqs["S${state}_${seq}"] ]]; then
                	((duplicate_overrep_seq_count++))
                    IFS=' ' read -r -a rep_record <<< "${all_rep_overrep_seqs["S${state}_${seq}"]}"
                    echo "* Duplicate representative detected >> '${seq}' (Record_ID: #${rep_record[0]}; ${rep_record[2]})"
                
                # (2) For derivative record duplicates:
                elif [[ -v all_der_overrep_records["S${state}_${seq}"] ]]; then
                	((duplicate_overrep_seq_count++))
                    IFS=' ' read -r -a der_record <<< "${all_der_overrep_records["S${state}_${seq}"]}"
                    echo "* Duplicate derivative detected >> '${seq}' (Record_ID: #${der_record[0]}; ${der_record[2]})"
                
                # Else if the record is missing:
                else
	                # Add the overrepresented sequence as a candidate:
	                candidate_seqs+=("$seq")
	                candidate_to_counts["$seq"]="$count"
                fi
            fi
            
        done < <(awk "/>>Overrepresented sequences/,/>>END_MODULE/" "Unmapped_seqs/fastqc_data.txt" | tail -n +2 | head -n -1 | grep -v "^#")

        if [[ "$duplicate_overrep_seq_count" -gt 0 ]]; then
        	echo "^^ Genome #${old_assembly} has revealed ${duplicate_overrep_seq_count} duplicates at total."
        	echo "   Duplicate overrepresented sequences won't be reclassified again in this state (State #${state})."
        fi

        if [[ "${#candidate_seqs[@]}" -gt 0 ]]; then

        	echo ""
	        echo "Step 1/4 >> Extracted ${#candidate_seqs[@]} candidate sequences from 'fastqc_data.txt'."

	        ### Representatives & Derivatives Analysis
	        echo "Step 1/4 >> Scanning the sequences for derivatives and representatives..."
	        echo ""

	        # Define and reset the variables for the analysis
			unset rep_der_descriptions
			unset record_ids_per_derivative
			unset der_seqs_per_rep
			declare -A rep_der_descriptions
			declare -A record_ids_per_derivative
			declare -A der_seqs_per_rep

			new_rep_seqs=()
			existing_rep_seqs=()
			new_der_seqs=()
			existing_der_seqs=()
			cumulative_overrep_seqs=()
			cumulative_rep_seqs=()
			cumulative_der_seqs=()

			cumulative_overrep_seqs=( "${candidate_seqs[@]}" )

			for seq_id in "${!all_rep_overrep_seqs[@]}"; do
				if [[ "$seq_id" == *"S${state}"* ]]; then
					IFS=' ' read -r -a record <<< "${all_rep_overrep_seqs["$seq_id"]}"
					seq="${record[1]}"
					cumulative_overrep_seqs+=("$seq")
				fi	
			done

			for seq_id in "${!all_der_overrep_records[@]}"; do
				if [[ "$seq_id" == *"S${state}"* ]]; then
					IFS=' ' read -r -a record <<< "${all_der_overrep_records["$seq_id"]}"
					seq="${record[1]}"
					cumulative_overrep_seqs+=("$seq")
				fi	
			done

			### ORS selection - Sorting mechanism:

			for i_rep_seq in "${!cumulative_overrep_seqs[@]}"; do
			    rep="${cumulative_overrep_seqs[$i_rep_seq]}"

			    for i_der_seq in "${!cumulative_overrep_seqs[@]}"; do
			        der_index_to_remove=""
			        der="${cumulative_overrep_seqs[$i_der_seq]}"

			        # Skip self-comparison
			        if [[ "$rep" == "$der" ]]; then
			        	continue
			        	
			        elif [[ "$rep" == *"$der"* && "${#rep}" -gt "${#der}" ]]; then
			            der_index_to_remove="$i_der_seq"

			        elif [[ "$der" == *"$rep"* && "${#der}" -gt "${#rep}" ]]; then
			            der_index_to_remove="$i_rep_seq"
			        fi

			        if [[ -n "$der_index_to_remove" ]]; then
			            der_seq="${cumulative_overrep_seqs[$der_index_to_remove]}"
			            # echo "DERIVATIVE DETECTED - $der_seq"

			            if [[ ! -v rep_der_descriptions["$der_seq"] ]]; then

			            	cumulative_der_seqs+=("$der_seq")
							if [[ ! -v all_der_overrep_records["S${state}_${der_seq}"] ]]; then
								record_id=$((${#all_der_overrep_records[@]} + 1))

								# Create a new derivative record:
																				 #1         #2       #3           #4 #5 (Frequency)
								all_der_overrep_records["S${state}_${der_seq}"]="$record_id $der_seq $old_assembly - ${candidate_to_counts[$der_seq]}"
								new_der_seqs+=("$der_seq")
								rep_der_descriptions["$der_seq"]="New derivative"
								echo "Found a new derivative - '${der_seq}'"
							else
								IFS=' ' read -r -a record <<< "${all_der_overrep_records["S${state}_${der_seq}"]}"
								existing_der_seqs+=("$der_seq")
								rep_der_descriptions["$der_seq"]="Existing derivative"
								# echo "Detected an existing derivative - '${der_seq}'"
							fi
						fi
			        fi
			    done
			done

			for rep_seq in "${cumulative_overrep_seqs[@]}"; do

				if [[ ! -v rep_der_descriptions["$rep_seq"] ]]; then

					# If the representative doesn't exist in the overrepresented sequences records
					if [[ ! -v all_rep_overrep_seqs["S${state}_${rep_seq}"] ]]; then
						rep_record_id=$((${#all_rep_overrep_seqs[@]} + 1))

						# Create a new representative record:
						                                              #1             #2       #3           #4 5  #6 (Frequency)                  #7    #8    9           10  12  14  16  18  20
						all_rep_overrep_seqs["S${state}_${rep_seq}"]="$rep_record_id $rep_seq $old_assembly - 0 ${candidate_to_counts[$rep_seq]} FALSE FALSE ${#rep_seq} - - - - - - - - - - - -"
						new_rep_seqs+=("$rep_seq")
						rep_der_descriptions["$rep_seq"]="New representative (RecordID #${rep_record_id}; ${old_assembly})"
					else
						IFS=' ' read -r -a rep_record <<< "${all_rep_overrep_seqs["S${state}_${rep_seq}"]}"
						rep_record_id="${rep_record[0]}"
						rep_der_descriptions["$rep_seq"]="Existing representative (RecordID #${rep_record_id}; ${rep_record[2]})"
						existing_rep_seqs+=("$rep_seq")
					fi

					# Iterate over all derivative sequences, and add recordID traces to them
					for der_seq in "${cumulative_der_seqs[@]}"; do

						if [[ "$rep_seq" == *"$der_seq"* ]]; then

							# Update the associated derivative sequences per each representative
							if [[ -v der_seqs_per_rep["$rep_seq"] ]]; then
								IFS=',' read -r -a der_seqs_per_rep_array <<< "${der_seqs_per_rep["$rep_seq"]}"
							else
								der_seqs_per_rep_array=()
							fi

							der_seqs_per_rep_array+=("$der_seq")
							der_seqs_per_rep_pattern=$(IFS=','; echo "${der_seqs_per_rep_array[*]}")
							der_seqs_per_rep["$rep_seq"]="$der_seqs_per_rep_pattern"

							# Update the associated representative recordIDs per each derivative
							if [[ -v record_ids_per_derivative["$der_seq"] ]]; then
								IFS=',' read -r -a record_ids_per_derivative_array <<< "${record_ids_per_derivative["$der_seq"]}"
							else
								record_ids_per_derivative_array=()
							fi

							record_ids_per_derivative_array+=("$rep_record_id")
							record_ids_per_derivative_pattern=$(IFS=','; echo "${record_ids_per_derivative_array[*]}")
							record_ids_per_derivative["$der_seq"]="$record_ids_per_derivative_pattern"
							
							IFS=' ' read -r -a der_record <<< "${all_der_overrep_records["S${state}_${der_seq}"]}"
							
							# Update the derivative records (based on the representatives counts):
							                                                 #1               #2               #3               #4 (Representatives_count)              #5 (Frequency)
							all_der_overrep_records["S${state}_${der_seq}"]="${der_record[0]} ${der_record[1]} ${der_record[2]} ${#record_ids_per_derivative_array[@]} ${der_record[4]}"

							if [[ "${der_record[2]}" == "$old_assembly" ]]; then
								rep_der_descriptions["$der_seq"]="New derivative, derived from ${#record_ids_per_derivative_array[@]} representatives (RecordID(s) #${record_ids_per_derivative[$der_seq]})"
							else
								rep_der_descriptions["$der_seq"]="Existing derivative, derived from ${#record_ids_per_derivative_array[@]} representatives (RecordID(s) #${record_ids_per_derivative[$der_seq]})"
							fi

						fi
					done
				fi
			done

			echo ""

			## Report derivatives for each representative:
			for rep_seq in "${new_rep_seqs[@]}"; do
				# Check if the representative has any derivative sequences associates
				if [[ -v der_seqs_per_rep["$rep_seq"] ]]; then
					IFS=',' read -r -a der_seqs_per_rep_array <<< "${der_seqs_per_rep["$rep_seq"]}"		

					echo "Found a new representative '$rep_seq' (${#rep_seq}bp) (RecordID #${record_id}; ${old_assembly}); It contains ${#der_seqs_per_rep_array[@]} derivative(s) that will be skipped:"
					for der_seq in "${der_seqs_per_rep_array[@]}"; do

						echo "* ${der_seq} (${#der_seq}bp)"
					done
				else
					echo "Found a new representative '$rep_seq' (${#rep_seq}bp) (RecordID #${record_id}; ${old_assembly}); No derivatives have been detected for this sequence."
				fi
				echo ""
			done

			## Update the cumulative representatives records (in the current state) -
			## to reflect the number of collapsed derivatives per representative
			cumulative_rep_seqs=( "${new_rep_seqs[@]}" "${existing_rep_seqs[@]}" )
			for rep_seq in "${cumulative_rep_seqs[@]}"; do
				IFS=' ' read -r -a rr <<< "${all_rep_overrep_seqs["S${state}_${rep_seq}"]}"
				IFS=',' read -r -a der_seqs_per_rep_array <<< "${der_seqs_per_rep["$rep_seq"]}"
				                                              #1       #2       #3       #4       #5 (Collapsed_derivatives)    #6       #7       #8       #9       #10      #11       #12       #13       #14       #15       #16       #17       #18       #19       #20       #21
				all_rep_overrep_seqs["S${state}_${rep_seq}"]="${rr[0]} ${rr[1]} ${rr[2]} ${rr[3]} ${#der_seqs_per_rep_array[@]} ${rr[5]} ${rr[6]} ${rr[7]} ${rr[8]} ${rr[9]} ${rr[10]} ${rr[11]} ${rr[12]} ${rr[13]} ${rr[14]} ${rr[15]} ${rr[16]} ${rr[17]} ${rr[18]} ${rr[19]} ${rr[20]}"
			done

			## Cumulative Representatives & Derivatives Analysis - Summary
			echo "--------------------- Cumulative Representatives & Derivatives Analysis ---------------------"
			echo "Old assembly (Current): ${old_assembly}"
			echo ""
			echo "Out of ${#cumulative_overrep_seqs[@]} cumulative overrepresented sequence(s) in State #${state}:"
			echo "  $(( ${#new_rep_seqs[@]} + ${#existing_rep_seqs[@]} )) representative(s), containing:"
			echo "    ${#new_rep_seqs[@]} NEW (unique) representative(s) (detected in the current assembly '${old_assembly}'):"
			for seq in "${new_rep_seqs[@]}"; do
				echo "    * '${seq}' - ${rep_der_descriptions["$seq"]}"
			done

			echo "    ^^ Unique representatives will be queued as candidate sequences for classification by BLAST."
			echo ""

			echo "    ${#existing_rep_seqs[@]} existing representative(s):"
			for seq in "${existing_rep_seqs[@]}"; do
				echo "    * '${seq}' - ${rep_der_descriptions["$seq"]}"
			done
					
			echo "    ^^ Existing representatives are all cumulative overrepresented sequences that were added in previous assemblies."
			echo "       This includes classified, explained and non-explained sequences."
			echo ""

			echo "  $(( ${#new_der_seqs[@]} + ${#existing_der_seqs[@]} )) derivative(s), containing:"
			echo "    ${#new_der_seqs[@]} NEW derivative(s) (detected in the current assembly '${old_assembly}'):"	
			for seq in "${new_der_seqs[@]}"; do
				echo "    * '${seq}' - ${rep_der_descriptions["$seq"]}"
			done

			echo ""
			echo "    ${#existing_der_seqs[@]} existing derivative(s):"	
			for seq in "${existing_der_seqs[@]}"; do
				echo "    * '${seq}' - ${rep_der_descriptions["$seq"]}"
			done
			echo "  ^^ Derivative sequences will be skipped and won't be queued as candidate sequences."
			echo "---------------------------------------------------------------------------------------------"
			echo ""

			### Process the Candidate Sequences 

			# Re-assign candidate sequences list to represent only the filter sequences
			candidate_seqs=( "${new_rep_seqs[@]}" )

			if [[ "${#candidate_seqs[@]}" -gt 0 ]]; then
				echo "Step 1/4 >> Queued ${#candidate_seqs[@]} representative sequnece(s) as queries for ${blast_type}..."

				# Create an empty temp query file
				> "$temp_query_file"

				# Queue the candidate sequences for BLAST submission
				for rep_seq in "${candidate_seqs[@]}"; do

			        # Read the representative overrepresented sequences records
			        IFS=' ' read -r -a rep_record <<< "${all_rep_overrep_seqs["S${state}_${rep_seq}"]}"
			        record_id="${rep_record[0]}"
			        count="${rep_record[4]}"

			        # Add the overrepresented sequence as a candidate:
			        candidate_seq_counts+=("$count")
			       	candidate_seq_ids+=("$record_id")

			       	echo -e ">Sequence_${record_id}\n${rep_seq}" >> "$temp_query_file"
			       	echo "* ${rep_seq} (RecordID: #${record_id})"
			    done			

			fi
		fi

	else
	    echo "CURATE >> Previous assembly ('$last_assemblyID') is not based on a genome, but rather on a protein-based classification."
	   	echo "          Therefore, CURATE will skip the Classification and Expansion step in '${new_assembly}', since there is no FastQC to work on."
	fi

    ## CHECKPOINT FOR GENOME/STATE-BASED ASSEMBLIES
    if [[ "$state" -le "$final_state" ]]; then
    	# If the current assembly has at least 1 representative overrepresented sequence to classify in BLAST
	    if [[ "${#candidate_seqs[@]}" -gt 0 ]]; then
	    	CGE_checkpoint=1
			next_instructions="Next_Genome"

		# Otherwise, if there are no sequences to classify, then go to the next state
		else
			echo ""
		    echo "Notice >> No new overrepresented sequences have emerged from genome #${old_assembly}."
		    if [[ "$old_assembly" == "S0_G0" ]]; then
		    	next_instructions="Finish_State"
		    	echo "          Without overrepresented sequences after the very first (Primary) STAR run, CURATE will have to abort"
		    	echo "          its iterative running procedure, and proceed to analyze the Preprocessing results."
			elif [[ "$state" -lt "$final_state" ]]; then
				next_instructions="Next_State"
				echo "          Therefore, CURATE will switch to the next classification state (State #${state} --> State #$((state + 1)))..."
			else
				next_instructions="Finish_State"
				echo "          Since CURATE has reached its final classification state (State #${state}), it will now process the sample results."
			fi
	    fi
    fi

    # Following the candidate sequences extraction, re-assign them as query sequences
    query_seqs=( "${candidate_seqs[@]}" )
    query_seq_counts=( "${candidate_seq_counts[@]}" )
    query_seq_ids=( "${candidate_seq_ids[@]}" )

    ### ============
    ## Step 2/4 >> Run a BLAST search for each overrepresented sequence
    ### ============

    if [[ "$CGE_checkpoint" -eq 1 ]]; then
        # Output the number of sequences extracted
        echo ""
        echo "Step 2/4 >> Submitting ${#query_seqs[@]} query overrepresented sequences to ${blast_type}..."
        echo "Following this process, $(( ${#query_seqs[@]} + 2 )) temporary files will be produced, containing:" 
       	echo "	All sequences: 'temp_blast.out' and 'temp_query.fasta', and:"
       	echo "	Per sequence: 'temp_blast_#.out' (Total: ${#query_seqs[@]})"
       	if [[ "$delete_temp_blast_files" == true && "$delete_temp_query_files" == true ]]; then
       		echo "All of these files will be removed after BLAST."
       	elif [[ "$delete_temp_blast_files" == true ]]; then
       		echo "$(( ${#blast_files[@]} + 1 )) temporary BLAST files will be removed after BLAST."
       	elif [[ "$delete_temp_query_files" == true ]]; then
       		echo "The tempory queries file 'temp_queries.fasta' will be removed after BLAST."
       	fi

        # Initialize "Overrepresented_seqs_tmp.tsv" output TSV file with header (18 columns)
        echo -e "Overrepresented_sequence\tCount\tQuery_acc_ver\tSubject_acc_ver\t%Identity\t%Query_coverage\tAlignment_length\tMismatches\tGap_opens\tQ.start\tQ.end\tS.start\tS.end\tAccession_length\tE-value\tBit_score\tScientific_name\tSubject_title" > Unmapped_seqs/Overrepresented_seqs_tmp.tsv

        echo ""
		echo "Running ${blast_type} over ${#query_seqs[@]} overrepresented sequence(s)..."
		echo "* Query sequence(s): ${#query_seqs[@]} overrepresented sequences"

		# --- Split around the placeholder safely ---
		# Find where "[output_format]" appears
		conv_output_format="\"${output_format}\""
		conv_cmd="${input_cmd//\[output_format\]/$conv_output_format}"

		echo "* Search type: ${blast_type} (for State #${state})"

		# Extract the BLAST database
		echo "* Database reference is set to '${blast_db}'"

		if [[ "$organism_reference_underscore" == "All" ]]; then
			echo "* Organism reference is set to *ALL* organisms (Non-organism specific)"
		else
			echo "* Organism reference is specific: '${organism_reference}' (${taxid_reference})"
		fi

		# Extract max target sequences (if set)
		if [[ "$input_cmd" == *"-max_target_seqs"* ]]; then
			max_target_seqs=$(echo "$input_cmd" | grep -oP '(?<=-max_target_seqs )\S+')
			echo "* Max target sequences are set to ${max_target_seqs}"
		fi

		# Extract the organism reference (if set)
		if [[ "$input_cmd" == *"sort"* ]]; then
			echo "* Results will be sorted based on one or more columns (see 'Command' below)"
		else
			echo "* NOTICE: Results are NOT sorted; it could make them unreproducible!"
		fi

		# --- Substitute placeholders ---
		# temp_query="Unmapped_seqs/$temp_query_file"
		# temp_output="Unmapped_seqs/$temp_blast_file"
		conv_cmd="${conv_cmd//\[temp_output\]/$temp_blast_file}"

		# Print the final command that will be executed (for the user's personal reference):
		echo "* Command: '$conv_cmd'"

		query_batch_size="${query_batch_sizes[$state]}"
		total_batches=$(( (${#query_seqs[@]} + query_batch_size -1) / query_batch_size ))
		seq_counter=0
		batch_size_counter=0
		batch_counter=1
		echo "* Query Batch Submission:"
		echo "  >> ${#query_seqs[@]} query sequences have been submitted in ${total_batches} batches (Batch size = ${query_batch_size} sequences/batch)"
		echo ""
		
		cumulative_waiting_penalty_sec=60
		failed_query_count=0

		# Create an empty all-outputs file
		> "$temp_blast_file"

		while read -r header && read -r seq; do
			((seq_counter++))
		    ((batch_size_counter++))
		   	if (( batch_size_counter == 1 )); then
				# Create an empty batch queries file
				tqb_file="Unmapped_seqs/temp_query_batch_${batch_counter}.fasta"
				> "$tqb_file"
			fi
			
		    echo -e "${header}\n${seq}" >> "$tqb_file"

			# If the batch size is full OR the sequence is the last query
		    # --> Close the batch, and submit it to BLAST
			if (( (batch_size_counter == query_batch_size) || (seq_counter == ${#query_seqs[@]} && batch_counter == total_batches) )); then
			    final_cmd="${conv_cmd//\[temp_query\]/$tqb_file}"
			            
		        echo "Submitted ${batch_size_counter} sequence(s) as Batch ${batch_counter}/${total_batches} for a ${blast_type} search... (Query file: '${tqb_file}')"
	            echo "Please wait - retrieving the hits is a BLAST-consuming process that can take a while..."
	            eval "$final_cmd" # <-- Execute the BLAST command here

	            # If BLAST has reached its 5th batch, increase the submission penalty
				if [[ "$batch_counter" -ge 5 ]]; then
	            	cumulative_waiting_penalty_sec=$((cumulative_waiting_penalty_sec + 60))
	            	echo "* For the next batch, CURATE will automatically penalize itself for +$cumulative_waiting_penalty_sec sec to lower the CPU and compute footprint..."

	            # If, for any other reason a high CPU usage is detected, CURATE will also increase the submission penalty
	            elif tail -n 1 "$path_to_log_file" | grep -qE "Warning|consumed a large amount of server CPU time|Error"; then
	            	cumulative_waiting_penalty_sec=$((cumulative_waiting_penalty_sec + 60))
	            	echo "* For the next batch, CURATE will automatically penalize itself for +$cumulative_waiting_penalty_sec sec to lower the CPU and compute footprint..."
	            fi

	            sleep "$cumulative_waiting_penalty_sec"

	            ### "Severe Error" handling:
	            # Sometimes, BLAST fails to process large batch sizes, or the servers might be overloaded.
	            # Therefore, CURATE can try to resolve these errors by splitting a specific-failed batch to 
	            # individual sequence queries and submit them one-by-one.

	            # Once all split-queries have been submitted, CURATE reverts back to batch-based submission
	            # if there are any batches left. In case CURATE fails again to submit the batch, it try splitting
	            # the batch again - and repeat the process.

	            # If the last line in the log file - "final_[date].out" contains a "Severe Error",
	            # catch it with quietly (-q) with the keywords "Severe Error / bad_request_id / unknown RID"
	            if tail -n 1 "$path_to_log_file" | grep -qE "Severe Error|bad_request_id|unknown RID"; then

	            	# Depending on the history of the batches, if BLAST retrieves a "Severe Error",
	            	# give it a cumulative time penalty of 60 seconds.
				    cumulative_waiting_penalty_sec=$((cumulative_waiting_penalty_sec + 60))

				    echo "Error >> FAILED to submit Batch ${batch_counter} correctly, due to a BLAST-related internal 'bad_request_id' severe error!"
				    echo "         Instead, CURATE will try to re-submit the queries one-by-one in ${cumulative_waiting_penalty_sec}-second intervals."
				    echo "         This process will start in one minute - and will cover all ${batch_size_counter} query sequences in Batch ${batch_counter}."
				    
				    ## Split the batch file to single-FASTA sequence files
				    # "^>" is the pattern match that tells "awk" to perform the action only if the line starts with ">"
				    # file=substr($1,2) ".fasta"
				    #   - "$1" -> Refers to the first word on the line, ">Sequence_#"
				    #   - "substr($1,2)"" -> Takes the substring of the first word, starting at the 2nd character
				    #     (this strips off ">")
				    #   - file=...".fasta" saves the name to a variable named "file" and adds ".fasta" extension
				    #   - "print > file" is the part the runs this extraction process for every sequence and redirects it
				    #     to the filename stored in the variable
				    #   - "$tbq_file" is the input batch file name
				    awk '/^>/ {file="Unmapped_seqs/" substr($1,2) ".fasta"} {print > file}' "$tqb_file"

				    # Delay the start by 60sec
				    sleep 60

				    split_query_counter=0
				    for split_file in Unmapped_seqs/Sequence_*.fasta; do

				    	# Extract the names of the individual sequences, by their headers
				    	split_file_name=$(basename "${split_file%.*}") #<--- Extract the sequence name by first stripping off the extension name and then the path.
				    	((split_query_counter++))

				    	# Inspect the current temporary BLAST output "temp_blast.out" for existing hits (if there are any)
				    	# - If there are, remove them, and let CURATE re-submit them and start over.
				    	# - If there are none, then let it CURATE proceed directly for re-submission.

				    	echo "Inspecting '$split_file_name' (${split_query_counter} out of ${batch_size_counter} queries) for existing hits..."

				    	# Check that the query sequence exists in "temp_blast.out"
				    	# If it does, then it means that every hit that is affiliated with "Sequence_#" needs to be filitered out
				    	if awk -v q="$split_file_name" '$1 == q {found=1; exit} END {exit !found}' "$temp_blast_file"; then
    						
    						echo "^^ At least one hit was found for '${split_file_name}'. Removing them from '${temp_blast_file}' before starting over..."

					    	# If the query sequence name = cell in 1st column "qaccver":
					    	# --> Skip the entire row
					    	# Otherwise, if there's no match:
					    	# --> Keep it as-is (let it print)	
    						awk -v q="$split_file_name" '$1 != q' "$temp_blast_file" > "Unmapped_seqs/temp_blast.out.tmp" 
    						rm "$temp_blast_file" #Remove the original temp copy
    						mv "Unmapped_seqs/temp_blast.out.tmp" "$temp_blast_file"

						else
    						echo "^^ No existing hits were found for '${split_file_name}'. CURATE will re-submit this query sequence to ${blast_type}."
						fi

						## Submit the sequences one-by-one

				    	echo "Submitted '${split_file_name}' (${split_query_counter} out of ${batch_size_counter} queries) for a ${blast_type} search... (Query file: '${split_file}')"
				    	
				    	final_cmd="${conv_cmd//\[temp_query\]/$split_file}"
				    	eval "$final_cmd" # <-- Execute the BLAST command here

				    	# Try seeing if the Severe Error repeats itself
				    	if tail -n 1 "$path_to_log_file" | grep -qE "Severe Error|bad_request_id|unknown RID"; then
				    		((failed_query_count++))
				    		echo "Error >> Submitting '$split_file_name' (#${failed_query_count}) has still resulted in an internal BLAST error."
				    		echo "         This sequence may NOT result in properly retrieved hits - please investigate."
				    	fi

				    	echo "* For the next submission, CURATE will now apply a submission penalty for +$cumulative_waiting_penalty_sec sec to lower the CPU and compute footprint..."
				    	sleep "$cumulative_waiting_penalty_sec" # <-- Cumulative penalty time for intervals!

				    done

				    # Remove the temporary single-sequence query files
				    rm Unmapped_seqs/Sequence_*.fasta

				fi

				# Count the batches
			    batch_size_counter=0
		        ((batch_counter++))
		    fi
		    
		done < "$temp_query_file"

		if [[ "$failed_query_count" -gt 0 ]]; then
			echo "^^ FETAL ERROR! ${failed_query_count} query sequences were not properly submitted to BLAST."
			echo "   Therefore, it is likely that the hits were not properly retrieved."
			echo "   Because it's likely an internal error in ${blast_type}, please investigate this manually."
			echo "   However, at the given moment, CURATE will proceed to analyze the hits..."
		else
			echo "All ${#query_seqs[@]} query sequences have been successfully submitted to ${blast_type}. Proceeding to analyze the hits..."
		fi

		count_successful_hit_rep_seqs=$(awk '{print $1}' "$temp_blast_file" | sort -u | wc -l)

        ## Master regulator: 
        ## Check if the algorithm managed to detect any hits - at least for one query sequence

		if [[ "$count_successful_hit_rep_seqs" -gt 0 ]]; then
			
			echo ""
			echo "Step 2/4 >> ${count_successful_hit_rep_seqs} (out of ${#query_seqs[@]}) overrepresented sequences have received at least one hit!"

			# Rename "temp_blast.out" to "templ_blast_raw.out" 
			# and reset "temp_blast.out"
			mv "$temp_blast_file" "Unmapped_seqs/temp_blast_raw.out"
			sleep 1
			> "$temp_blast_file"

			### Retrieve the organism references for each hit

			# temp_output="Unmapped_seqs/temp_blast.out"
			# unset acc_to_organisms
			# declare -A acc_to_organisms
			# esearch_db="nucleotide"

			fetched_acc_to_organisms=0
			extracted_accessions_to_fetch=()

			# Read the preprocessed BLAST aggregated output and add all accessions that are in it
			while IFS=$'\t' read -r _ subject_acc_id _ _ _ _ _ _ _ _ _ _ _ _ _ _; do
				extracted_accessions_to_fetch+=("$subject_acc_id")
			done < "Unmapped_seqs/temp_blast_raw.out"

			# For each accession:
			# Check if it has a metadata; if it does, then skip it.
			# Otherwise: Retrieve the organism name that is associated to the accession and add to metadata
			for subject_acc_id in "${extracted_accessions_to_fetch[@]}"; do
				if [[ ! -v acc_to_organisms["${esearch_db}_${subject_acc_id}"] ]]; then
					((fetched_acc_to_organisms++))
					acc_to_organisms["${esearch_db}_${subject_acc_id}"]="-"
					# Sends a request to E-utils:
					# - Retrieves the JSON metadata structure
					# - Pipes into jq -r which extracts the UID number, followed by the final organism name extraction
					sciname=$(curl -s "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/esummary.fcgi?db=${esearch_db}&id=${subject_acc_id}&retmode=json&tool=CURATE${NCBI_API_PARAMETER}" | jq -r '.result | .uids[0] as $uid | .[$uid].organism')
					acc_to_organisms["${esearch_db}_${subject_acc_id}"]="$sciname"
					echo "Accession '$subject_acc_id' --> Organism reference: '$sciname'"
					sleep "$E_utils_delay_between_requests"
				fi
			done

			if [[ "$fetched_acc_to_organisms" -gt 0 ]]; then
				echo "* Fetched ${fetched_acc_to_organisms} [new] identified accessions for the latest hits. (see above ^^)"	
			else
				echo "* Organism metadata is up-to-date with all accessions that were retrieved from the latest hits."
			fi
			echo "* Total number of accessions with organism metadata: ${#acc_to_organisms[@]}"
			echo ""
			
                                    #1           #2             #3           #4             #5               #6       #7       #8      #9    #10     #11   #12   #13     #14       #15             #16
			while IFS=$'\t' read -r query_acc_id subject_acc_id per_identity per_q_coverage alignment_length mismatch gap_open q_start q_end s_start s_end s_len e_value bit_score scientific_name subject_title; do
				fetched_reference="${acc_to_organisms["${esearch_db}_${subject_acc_id}"]}"
				#        #1               #2                 #3               #4                 #5                   #6           #7           #8          #9        #10         #11       #12       #13         #14           #15                   #16
				echo -e "${query_acc_id}\t${subject_acc_id}\t${per_identity}\t${per_q_coverage}\t${alignment_length}\t${mismatch}\t${gap_open}\t${q_start}\t${q_end}\t${s_start}\t${s_end}\t${s_len}\t${e_value}\t${bit_score}\t${fetched_reference}\t${subject_title}" >> "$temp_blast_file"
			done < "Unmapped_seqs/temp_blast_raw.out"

			# Split "temp_blast.out" to "temp_blast_[record_ID].out" (separate per-query specific output files)
			# - Read the contents of "blast.out"
			# - Extract the first column ($1), where "Sequence_#" (query names) are
			# - Split (with "split") the first column ($1) to an array (a), based on the delimiter "_"
			# - In AWK, array indices start from 1, and therefore:
			#   * a[1] = "Sequence" and: 
			#   * a[2] = "#" (Record_ID)
			# - Redirect the entire line (with "print") to "temp_blast_#.out"

			awk '{ 
			  split($1, a, "_"); 
			  print > ("Unmapped_seqs/temp_blast_" a[2] ".out") 
			}' "$temp_blast_file"

			echo "Studying and analyzing the hits from each query sequence ..."

			# Iterate over each overrepresented sequence and perform a BLAST search:
	        for i in "${!query_seqs[@]}"; do

	        	# Retrieve the details of the sequence from "so-far" known records
	        	record_id="${query_seq_ids[$i]}"
	        	seq="${query_seqs[$i]}"

	            echo "* Studying and analyzing Sequence #${record_id} - '${seq}'..."

	            # Check if the raw BLASTn output (temp_blast_[n].out) has been created for each overrepresented sequence
	            # (In other words: Check if there are any hits for that particular overrepresented sequence)
	            blast_file="Unmapped_seqs/temp_blast_${record_id}.out"

	            # If the BLAST file output was generated, it means that there is at least one hit!
	            if [[ -f "$blast_file" ]]; then
	                # Sort by:
	                # Descending order --> Identity (Column 3), Query Coverage (Column 4), and Accession Length (Column 12)
	                # best_hit=$(sort -k3,3gr -k4,4gr -k13,13gr -k2,2r "${blast_files[$i]}" | awk 'NR==1')
	                best_hit=$(head -n 1 "$blast_file")

	                # Check if the overrepresented sequence was matched with the best hit
	                # If not, skip it.
	                hits_per_seq=$(wc -l < "$blast_file")

	                # Extract the statistics per each overrepresented sequence
	                current_classified_rep_seqs+=("$seq")

	                echo "  ^^ Found ${hits_per_seq} hit(s) for Sequence #${record_id}! (Progress: $((i + 1))/${#query_seqs[@]} sequence(s))"

	                # 1. Join "Overrepresented seq." + "Count" + [16 columns from 'temp_blast_[n].out'] 
	                # 2. Add the best match for "Overrepresented_seqs.tsv"
                    echo -e "${seq}\t${query_seq_counts[$i]}\t${best_hit}" >> Unmapped_seqs/Overrepresented_seqs_tmp.tsv  

	            else
	                current_unclassified_rep_seqs+=("$seq")
	                current_failed_rep_seqs+=("$seq")

	                echo "  ^^ No hits were found for Sequence #${record_id}! (Progress: $((i + 1))/${#query_seqs[@]} sequence(s))"
	                echo "     It will be skipped for the current state (State #${state}) and flagged as biologically unexplained."
	            fi
	            
	        done

	        # Switch to CGE Checkpoint 2
			CGE_checkpoint=2

        else
            echo ""
            echo "Notice >> We couldn't find any ${blast_type}-related hits across all query sequences for current assembly #${old_assembly}."

            # In case none of the representative sequences have received at least one hit,
            # flag all of the query sequences (in the current assembly) as:
            # >> Unclassified AND Failed
            current_unclassified_rep_seqs=("${query_seqs[@]}") 
            current_failed_rep_seqs=("${query_seqs[@]}") 

            if [[ "$new_assembly" != "$old_assembly" && "$new_assembly" == *"G"* ]]; then
            	echo "* New assembly #${new_assembly} won't be created - given no hits that could build a contigs-based genome."
            fi

            if [[ "$state" -lt "$final_state" ]]; then
            	next_instructions="Next_State"
            	echo "* CURATE will switch from State #${state} to State #$((state + 1)) in the next iteration..."
            elif [[ "$state" -eq "$final_state" ]]; then
            	next_instructions="Finish_State"
            	echo "* State #${state} is the final state! Therefore, we will move on to analyze the sample outputs."
            fi
            
        fi
    fi

    ### ============
    ### Step 3/4 >> Filter the Overrepresented_seqs.tsv and remove hit duplicates:
    ### ============

    if [[ "$CGE_checkpoint" -eq 2 ]]; then
        echo "Step 3/4 >> ${#current_classified_rep_seqs[@]} sequences will be filtered based on State ${state}'s classification attempts and conditions (See below.)"

        # Initialize "Overrepresented_seqs_cleaned.tsv" output TSV file with header (18 columns)
        echo -e "Overrepresented_sequence\tCount\tQuery_acc_ver\tSubject_acc_ver\tAttempt\t%Identity\t%Query_coverage\tAlignment_length\tMismatches\tGap_opens\tQ.start\tQ.end\tS.start\tS.end\tAccession_length\tE_value\tBit_score\tScientific_name\tSubject_title" > Unmapped_seqs/Overrepresented_seqs_cleaned.tsv

        echo ""
		echo "------- Classification Attempt(s) -------"
		assigned_classification_attempts="${#min_identity_relaxed_filter[@]}"
		echo "State #${state} is designated with ${assigned_classification_attempts} classification attempt(s)."
		echo "It has the following minimum thresholds to filter the hits:"
		echo ""
		echo "Attempt No.  Identity%  Query Coverage%"
		for attempt_index in "${!min_identity_relaxed_filter[@]}"; do
			attempt_count=$((attempt_index + 1))
			echo "${attempt_count}.  ${min_identity_relaxed_filter[$attempt_index]}  ${min_query_coverage_relaxed_filter[$attempt_index]}"
		done
		echo ""
		echo "-----------------------------------------"
		echo ""

        # Read the results from "Overrepresented_seqs_tmp.tsv":
        while IFS=$'\t' read -r seq count query_acc_id subject_acc_id per_identity per_q_coverage alignment_length mismatch gap_open q_start q_end s_start s_end s_len e_value bit_score scientific_name subject_title; do
            # Convert Identity%'s and Query_Coverage%'s floating point numbers (.000) to integers by rounding 
            # to the closest integer
			per_identity=$(printf "%.0f" "$per_identity")
			per_q_coverage=$(printf "%.0f" "$per_q_coverage")

            #echo "Debugging: ${seq} ; Identity=${per_identity}%, Query coverage=${per_q_coverage}%"

		    # Start a loop of attempts per each sequence:
		    for ((attempt_index=0; attempt_index<assigned_classification_attempts; attempt_index++)); do
		    	# Count the attempts
		    	attempt_count=$((attempt_index + 1))

		    	### NEW VERSION:
		    	assigned_min_id="${min_identity_relaxed_filter[$attempt_index]}"
		    	assigned_min_qc="${min_query_coverage_relaxed_filter[$attempt_index]}"

				scientific_name="${scientific_name// /_}" # Replace space with underscores (to make it compatible with the TSV table)
				subject_title="${subject_title// /_}" #Replace the space characters with "_" in the subject title

				# Get the latest sequence-related records
				IFS=' ' read -r -a record <<< "${all_rep_overrep_seqs["S${state}_${seq}"]}"

				# Update "Classified Assembly" with current assembly
				record[3]="$new_assembly"

            	# Flag a representative sequence as PASSED if its hit satisfies both:
            	# * %Identity >= Min. Identity Threshold
            	# * %Query coverage >= Min. Query Coverage Threshold
	            if [[ "$per_identity" -ge "$assigned_min_id" && "$per_q_coverage" -ge "$assigned_min_qc" ]]; then
	            	
	            	record[6]="TRUE" 

	                seqs_to_accs["$seq"]="$subject_acc_id"
	                current_explained_rep_seqs+=("$seq")
	                subject_acc_ids_tmp+=("$subject_acc_id")
	                subject_titles+=("$subject_title")

	                # Add to the "Overrepresented_seqs_cleaned.tsv":
	                echo -e "${seq}\t${count}\t${query_acc_id}\t${subject_acc_id}\t${per_identity}\t${per_q_coverage}\t${alignment_length}\t${mismatch}\t${gap_open}\t${q_start}\t${q_end}\t${s_start}\t${s_end}\t${s_len}\t${e_value}\t${bit_score}\t${scientific_name}\t${subject_title}" >> Unmapped_seqs/Overrepresented_seqs_cleaned.tsv
	                echo "${query_acc_id} '${seq}' (${subject_acc_id}) has PASSED Attempt #${attempt_count}'s filtering! (Identity=${per_identity}% [>=${assigned_min_id}%] ; Query Coverage=${per_q_coverage}% [>=${assigned_min_qc}%])"

	            # Otherwise; skip the representative (in a given attempt):
	            else
	            	echo "${query_acc_id} '${seq}' (${subject_acc_id}) has FAILED to pass Attempt #${attempt_count}'s filtering! (Identity=${per_identity}% ; Query Coverage=${per_q_coverage}%)"
				fi

	            # Update the records and status of the sequence:   
	            #                                         1            2            3            4            5            6            7            8            9            10               11                12          13            14       15                  16                17              18         19           20                 21
	            # 							              RecordID 	   Overrep_seq  Orig_assem   Class_assem  Collapsed    Frequency    Explained    Incorpor.    Query_length Attempt 		    Hit_acc_ID        Hit_type    Hit_source    Hit_len  Alignment_length    Query_coverage    Identity        E_value    Bit_score    Hit_organism_ref   Hit_subject        
	            all_rep_overrep_seqs["S${state}_${seq}"]="${record[0]} ${record[1]} ${record[2]} ${record[3]} ${record[4]} ${record[5]} ${record[6]} ${record[7]} ${record[8]} ${attempt_count} ${subject_acc_id} ${hit_type} ${blast_type} ${s_len} ${alignment_length} ${per_q_coverage} ${per_identity} ${e_value} ${bit_score} ${scientific_name} ${subject_title}"

	            # If "Explained" status is "TRUE":
				if [[ "${record[6]}" == "TRUE" ]]; then
	            	break # Once the sequence has passed the filters once, exit the loop entirely, 
	            		  # and continue to the next sequence!
				fi

	        done
        
        done < <(tail -n +2 Unmapped_seqs/Overrepresented_seqs_tmp.tsv)  # Skip header

        # Update the status of unexplained or unclassified sequences

        for seq in "${current_classified_rep_seqs[@]}"; do
        	explained_status=false
	       	for explained_seq in "${current_explained_rep_seqs[@]}"; do
	       		if [[ "$seq" == "$explained_seq" ]]; then
	       			explained_status=true
	       		fi
	       	done

	    	if [[ "$explained_status" == false ]]; then
	       		current_unexplained_rep_seqs+=("$seq")
	       		current_failed_rep_seqs+=("$seq")
	    	fi
	    done

		# Re-index the array to eliminate indice-gaps 
		# (it ensures that the indexes are contiguous - 0, 1, 2, and so on.)
 
        # Current FAILED sequences:
        # FAILED sequences include the next-State queued sequences (cumulative) from:
        # - Step 2 - Checks if there are no hits
        # - Step 3 - Checks if the sequence PASSED the filters
       	# current_failed_rep_seqs=( "${current_unclassified_rep_seqs[@]}" "${current_unexplained_rep_seqs[@]}" )

       	echo "^^ ${#current_explained_rep_seqs[@]} (out of ${#current_classified_rep_seqs[@]}) classified sequence(s) have PASSED the filters! (explained)"

        # Reduce the requested subject accession list to unique items only!
        requested_subject_acc_ids=($(printf "%s\n" "${subject_acc_ids_tmp[@]}" | awk '!seen[$0]++'))
        requested_subject_acc_ids_before_filtering=("${requested_subject_acc_ids[@]}")

        ### SAFE CHECK - 
        ### Confirm that the none of the filtered accessions exist in the sample-accession history

        if [[ "$new_assembly" == *"G"* ]]; then

        	preexisting_accessions=0
        	if [[ "${#requested_subject_acc_ids[@]}" -gt 0 ]]; then
        		echo ""
        		echo "Checking if the new accessions were already genome-incorporated or classified before ..."

	        	for i in "${!requested_subject_acc_ids[@]}"; do
	        		req_acc="${requested_subject_acc_ids[$i]}"
	        		acc_exists=false
	        		for existing_acc in "${acc_seq_list_per_state[@]}"; do
	        			if [[ "$req_acc" == "$existing_acc" ]]; then
	        				acc_exists=true
	        				break
	        			fi
	        		done

	        		# If the accession was already classified before, remove it from the "requested accession list to be retrieved"
	        		if [[ "$acc_exists" == true ]]; then
	        			unset requested_subject_acc_ids[$i]
	        			((preexisting_accessions++))
	        			echo "* Accession '$req_acc' already exists in a previous genome version in State #${state}!"
	        			echo "  Therefore, its sequence won't be incorporated again into thhe current genome."
	        		fi
	        	done
        	fi
        	
			# Re-index the array to eliminate indice-gaps 
			# (it ensures that the indexes are contiguous - 0, 1, 2, and so on.)
			requested_subject_acc_ids=("${requested_subject_acc_ids[@]}")
			
        	unique_accessions=$((${#requested_subject_acc_ids_before_filtering[@]} - preexisting_accessions))

        fi

       	echo ""
       	echo "----------------------- Filtered Sequences Overview -----------------------"
       	echo "Old assembly: ${old_assembly}"
       	echo "New assembly: ${new_assembly}"
       	echo ""
       	echo "### Overrepresented sequences filtering ###"
       	echo "Classification attempt(s): ${assigned_classification_attempts}"
       	echo ""
        echo "Out of NEW ${#query_seqs[@]} query overrepresented sequences in Assembly #${old_assembly}:"
        echo "  ${#current_classified_rep_seqs[@]} classified sequences (received at least one hit), containing:"
        echo "    ${#current_explained_rep_seqs[@]} explained sequences (PASSED & classified)"
        echo ""
        echo "  ${#current_failed_rep_seqs[@]} FAILED sequences (unexplained):"
        echo "    ${#current_unexplained_rep_seqs[@]} sequences classified (FAILED to pass filters, but received hits)"
        echo "    ${#current_unclassified_rep_seqs[@]} unclassified sequences (FAILED to received hits)"

        echo ""
        if [[ "${#current_failed_rep_seqs[@]}" -gt 0 ]]; then
        	echo "  ^^ FAILED sequences will be flagged as unexplained in the current State #${state}."
        	echo "     However, in a future State-based classification, they may be re-classified/explained."
        else
        	echo "  ^^ All query sequences appear have been classified and they PASSED the filters."
        fi

        echo ""
        echo "### Accession IDs filtering ###"

        if [[ "${#requested_subject_acc_ids_before_filtering[@]}" -gt 0 ]]; then

        	if [[ "$state" -eq 0 ]]; then

	        	echo "Out of ${#requested_subject_acc_ids_before_filtering[@]} PASSING accession identifier(s):"
	        	echo "  ${unique_accessions} accession(s) are unique to the genome."
	        	if [[ "$unique_accessions" -gt 0 ]]; then
	        		echo "  ^^ These unique accessions will be queued for NCBI to retrieve their original full length sequences!"
	        	fi
	        	echo "  ${preexisting_accessions} accession(s) are repetitive (already exist in the genome.)"
	        	if [[ "$preexisting_accessions" -gt 0 ]]; then
	        		echo "  ^^ Repetitive accessions won't be classified or used for genome expansion again."
	        	fi

	        else
	        	echo "${#requested_subject_acc_ids[@]} accession identifier(s) will be queued for NCBI to retrieve their original full length sequences!"
	    	fi
	    	
	    else
	    	echo "There are no new and unique accessions that are queued for NCBI in this assembly!"
        fi

       	echo "---------------------------------------------------------------------------"
       	echo ""

       	# Make sure that there is at least:
       	# - One Explained (PASSED) overrepresented sequence
       	# -
       	if [[ "${#current_explained_rep_seqs[@]}" -gt 0 && "${#requested_subject_acc_ids[@]}" -gt 0 ]]; then
       		CGE_checkpoint=3
       	else
       		next_instructions="Next_State"
       		echo "* NOTICE! None of the ${#current_classified_rep_seqs[@]} overrepresented sequences have PASSED the hit filters."
       		if [[ "$new_assembly" == *"G"* ]]; then
       			echo "  For this genome-based assembly, there are no contigs that can assemble Genome #${new_assembly}."
       		fi	
       		echo "  CURATE will finish this state and move on to the next one."
       	fi
    fi

    ### ============
    ### Step 4/4 >> Extract the original FASTA sequences of the respective cleaned overrepresented sequences
    ### ============

	if [[ "$CGE_checkpoint" -eq 3 ]]; then
        echo "Step 4/4 >> Retrieving ${#requested_subject_acc_ids[@]} original full-length sequence(s) (represented by ${#subject_acc_ids_tmp[@]} explained representative(s)) ..."
        echo ""

        if [[ "$new_assembly" == *"G"* ]]; then
        	> "Unmapped_seqs/$new_assembly_fasta"
        	> "Unmapped_seqs/$new_assembly_gff3"
        	len_unit="bp"
        else
        	len_unit="a.a."
        fi

        for i in "${!requested_subject_acc_ids[@]}"; do
            # Extract the accession numbers of the best hit (Subject acc.ver, like "OZ114125.1", and query accession too.)
            subject_acc_id=${requested_subject_acc_ids[$i]}
            # # Query accession is used for debugging.
            # query_acc_id=${query_acc_ids[$i]}

            # Extract the description / subject title
            subject_title=${subject_titles[$i]}

            # Fetch and retrieve the full FASTA sequence from NCBI
            # - esearch searches for the original sequence based on the best hit
            # - efetch pulls it from the database (downloads it)

            sleep "$E_utils_delay_between_requests" # Wait 3 seconds between requests

            echo "* Communicating with NCBI's e-utils to retrieve the original ${esearch_db} sequence of accession hit '${subject_acc_id}'... ($((i + 1))/${#requested_subject_acc_ids[@]} accessions)"

            # Get the original sequence length
            # -L parameter allows redirection to download the text file
            # -s retrieves the sequence silently without logs
            full_sequence=$(curl -L -s "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/efetch.fcgi?db=${esearch_db}&id=${subject_acc_id}&rettype=fasta&retmode=text&tool=CURATE${NCBI_API_PARAMETER}" | sed '1d')
            # full_sequence=$(esearch -db "$esearch_db" -query "$subject_acc_id" | efetch -format fasta | sed '1d')
            original_seq_length=$(echo "$full_sequence" | tr -d '\n' | wc -c)    
            original_seq_lengths+=("$original_seq_length")
            
            overrep_seqs_per_accession=()

            for seq_key in "${!seqs_to_accs[@]}"; do
            	IFS=' ' read -r -a record <<< "${all_rep_overrep_seqs["S${state}_${seq_key}"]}"
            	# Check if sequence-key's value matches the current accession
            	if [[ "${seqs_to_accs["$seq_key"]}" == "$subject_acc_id" ]]; then
            		overrep_seqs_per_accession+=("$seq_key")
            		overrep_seqs_per_assembly+=("$seq_key")

            		if [[ "$original_seq_length" -gt 0 ]]; then

            			# Check if record[13] (BLAST-reported accession length, Column 14) is NOT equal to the original retrieved length.
            			# If not equal, it will be corrected to the retrieved accession length!
           				if [[ "${record[13]}" != "$original_seq_length" ]]; then
            				echo "  * NOTICE: Accession '${subject_acc_id}' (matched by representative RecordID #${record[0]}) has a real length of ${original_seq_length}${len_unit}, instead of ${record[13]}${len_unit} as reported by ${blast_type}."
            				echo "    Therefore, CURATE will correct the sequence length for this record: ${record[13]}${len_unit} ---> ${original_seq_length}${len_unit}"
            				record[13]="$original_seq_length"
            			fi

            			if [[ "$new_assembly" == *"G"* ]]; then
            				record[7]="TRUE" #<-- Flags "Incorporated" (Column 8) as TRUE                            
                            current_incorp_seqs+=("$seq_key")
                        else
                        	current_unincorp_seqs+=("$seq_key")
                        fi

                        # Update the representative records:
                        #                                             #1           #2           #3           #4           #5           #6           #7           #8           #9           #10          #11           #12           #13           #14           #15           #16           #17           #18           #19           #20           #21
                        all_rep_overrep_seqs["S${state}_${seq_key}"]="${record[0]} ${record[1]} ${record[2]} ${record[3]} ${record[4]} ${record[5]} ${record[6]} ${record[7]} ${record[8]} ${record[9]} ${record[10]} ${record[11]} ${record[12]} ${record[13]} ${record[14]} ${record[15]} ${record[16]} ${record[17]} ${record[18]} ${record[19]} ${record[20]}"

                    else
                        current_unincorp_seqs+=("$seq_key")
                    fi     
            	fi
            done

            echo "  * Accession '${subject_acc_id}' is represented by ${#overrep_seqs_per_accession[@]} overrepresented sequences in State #${state}"

            if [[ "$original_seq_length" -gt 0 ]]; then
            	retrieved_subject_acc_ids+=("$subject_acc_id")
            	echo "* Success! Accession '${subject_acc_id}' has retrieved a full-length ${esearch_db} sequence [${original_seq_length}${len_unit}]."

            	## STAR-supported formatting of Nucleotide FASTA entries:
            	if [[ "$new_assembly" == *"G"* ]]; then
                    echo -e ">${subject_acc_id} ${assembly_type}:contig contig:${genome_build}:${subject_acc_id}:1:${original_seq_length}:1 REF\n${full_sequence}" > "Unmapped_seqs/${subject_acc_id}.fasta"
                    echo -e ">${subject_acc_id} ${assembly_type}:contig contig:${genome_build}:${subject_acc_id}:1:${original_seq_length}:1 REF\n$full_sequence" >> "Unmapped_seqs/$new_assembly_fasta"
                	echo "  It's now incorporated to the [newest] Genome #${new_assembly}."
                ## UniProt-supported formatting of Protein FASTA entries:
                else
                	echo -e ">sp|${subject_acc_id}|${subject_title}\n${full_sequence}" > "Unmapped_seqs/${subject_acc_id}.fasta"
            	fi
           	else
           		unretrieved_subject_acc_ids+=("$subject_acc_id")
           		echo "* ERROR! Accession '${subject_acc_id}' did NOT retrieve any sequence! Perhaps a possible internal server error; please investigate."
            fi
        done

        # Extract the unique accessions (per genome)
        mapfile -t unique_overrep_seqs_per_assembly < <(printf "%s\n" "${overrep_seqs_per_assembly[@]}" | sort -u)

        if [[ "${#unretrieved_subject_acc_ids[@]}" -gt 0 ]]; then
        	echo "* ERROR! FAILED to retrieve ${#unretrieved_subject_acc_ids[@]} (out of ${#requested_subject_acc_ids[@]}) requested accession sequences."
            echo "  Perhaps there was a communication error or the sequence may be missing from the database. Please verify this manually."
        	echo "  CURATE cannot continue without retrieving all accessions, and therefore, the job will be brought to a halt."
        	exit 1        	
        fi

    ### ============
    ### Update the GFF3 (GTF) annotations file
    ### ============

    	# Before adding annotations, ensure that:
    	# - The assembly is genome-based
    	# - All accessions have been retrieved
        if [[ "$new_assembly" == *"G"* && "${#unretrieved_subject_acc_ids[@]}" -eq 0 ]]; then

            # Create a local GTF file:

        	echo -e "##gff-version 3" > "Unmapped_seqs/$new_assembly_gff3"

            for i in "${!retrieved_subject_acc_ids[@]}"; do
                subject_acc_id=${retrieved_subject_acc_ids[$i]}
                end=${original_seq_lengths[$i]}
                echo -e "##sequence-region   ${subject_acc_id} ${end}" >> "Unmapped_seqs/$new_assembly_gff3"
            done

            # Capture the organism-specific genome metadata section based on the older/original GFF3 file,
            # and update the new GFF3 file with that metadata:
            # if [[ "$organism_reference" == "All" ]]; then
            # 	echo -e "#!genome-build CURATE-built Metagenome Reference" >> "Unmapped_seqs/$new_assembly_gff3"
            # else
            # 	echo -e "#!genome-build CURATE-built ${organism_reference} Reference" >> "Unmapped_seqs/$new_assembly_gff3"
            # fi
        	echo -e "#!genome-build CURATE-built ${organism_reference} Reference Contigs" >> "Unmapped_seqs/$new_assembly_gff3"
        	echo -e "#!genome-version ${new_assembly}" >> "Unmapped_seqs/$new_assembly_gff3"
        	echo -e "#!genome-date $(date +%Y-%m)" >> "Unmapped_seqs/$new_assembly_gff3"
            # else
            # 	awk '/^##gff-version 3/, !/^#/' "$path_to_old_gff3" | grep '^#!' >> "Unmapped_seqs/$new_assembly_gff3"
            # fi

            # Update both GFF3 files with the annotations of the retrieved original sequences:
            # (1) SeqID - Accession/contig ID identifier
            # (2) Source - Database that the annotation originates from [NCBI's Entrez-direct, aka E-Direct]
            # (3) Type - Structure of the data [sequence]
            # (4) Start - Starting base of the sequence [1, always]
            # (5) End - Last base of the sequence [Length of the contig]
            # (6) Score - .
            # (7) Strand - Strand type (+/-), extracted by BLAST's hit result
            # (8) Phase - Coding sequence features / reading frame
            # (9) Attributes - Metadata that helps trace back the sequence classifications/characteristics.
            #     Our full sequences are extracted based on overrepresented sequences mapped using BLASTn,
            #     and so, here are the suggested metadata attributes:
            #     [ID, Name, Description, Sequence_length, Blast_hit, E_value, Bit_score] 
 
            for i in "${!retrieved_subject_acc_ids[@]}"; do
                subject_acc_id=${retrieved_subject_acc_ids[$i]}
                source="."
                type="exon"
                start=1
                end=${original_seq_lengths[$i]}
                score="."
                # Determine the strand type based on the s_start and s_end coordinates:
                # 1) If Start < End --> (+)
                # 2) If Start > End --> (-)
                if [[ "${s_starts[$i]}" -lt "${s_ends[$i]}" ]]; then
                    strand="+"
                else
                    strand="-"
                fi
                phase="."
                attributes="ID=gene_${subject_acc_id};Name=hypothetical_gene_${subject_acc_id}"
                # OZ25432   NCBI_Entrez_Direct   sequence   1   150   .   +   .   ID=Sequence_46;Name=Sequence_46;Description=Chain L5, 28S rRNA;Sequence_length=150;Source_sequence=full_sequence_46;Blast_hit=8UKB_L5;E_value=5.84e-16;Bit_score=93.5
                        #1                   2          3        4         5       6         7          8         9
                echo -e "${subject_acc_id}\t${source}\t${type}\t${start}\t${end}\t${score}\t${strand}\t${phase}\t${attributes}" >> "Unmapped_seqs/$new_assembly_gff3"
            done

            ### Copy both the FASTA and GFF3 files to the new designated genome directory
            mkdir -p "../$new_assembly/Genome" # Ensure that the destination directory exists.
            cp "Unmapped_seqs/$new_assembly_fasta" "../$new_assembly/Genome"
            cp "Unmapped_seqs/$new_assembly_gff3" "../$new_assembly/Genome"

            # Update the history of sample accessions with the new added accessions
            acc_seq_list_per_state+=("${retrieved_subject_acc_ids[@]}")

            echo ""
            echo "* Successfully created Genome #${new_assembly} (FASTA & GFF3) with ${#retrieved_subject_acc_ids[@]} new accession(s)."
            echo "  ${#unique_overrep_seqs_per_assembly[@]} overrepresented sequence(s) represent this assembly."

        elif [[ "$new_assembly" != *"G"* && "${#unretrieved_subject_acc_ids[@]}" -eq 0 ]]; then
        	echo "Step 4/4 >> Assembly #${new_assembly} is protein-based; it won't be integrated into a genome of its own."
        	echo "            Therefore, it also won't have any GFF3-related metadata and annotations."
        fi

        CGE_checkpoint=4

    fi

    ### ============
    ### Process the CGE Results
    ### ============

    ### CLEAN UP TOOL FOR SPECIFIC GENOME-BASED ASSEMBLIES
    ### CAREFUL! This clean-up tool must be in this chunk of lines (between Checkpoint 2 to Checkpoint 3)

    # It's relevant for either one of following genome-based assembly cases that reached UNTIL THIS POINT:
    # Checkpoint 0 --> No new representatives were extracted
    # Checkpoint 1 --> No hits were found 
    # Checkpoint 2 --> No hits that were found have PASSED

	if [[ "$CGE_checkpoint" -le 2 ]]; then
	    if [[ "$new_assembly" == *"G"* && "$new_assembly" != "$old_assembly" ]]; then
	        rm -rf "../${new_assembly}"
	        echo ""
	        echo "Clean-up >> Removed unused Genome #${new_assembly}'s directory from the sample's directory..."
	    	echo ""
	    fi    	
	    new_assembly="-"
	fi

	## Create the summary statistics TSVs or update it (based on genome version)

	## Paths
    assemblies_tsv="../outputs/Assemblies.tsv"
    assembly_tsv="../outputs/Assembly_${old_assembly}.tsv"

	if [[ "$new_assembly" == *"G"* && "$CGE_checkpoint" -ge 3 ]]; then
	    genome_expansion_status="Enabled"
	else
	    genome_expansion_status="Disabled"
    fi

	# If Step 2 was completed successfully, retrieve BLAST-hit related statistics
    if [[ "$CGE_checkpoint" -ge 2 ]]; then
        total_hits=0

        if [[ "${#current_classified_rep_seqs[@]}" -gt 0 ]]; then
        	hits_per_seq_list=()

	        for seq in "${current_classified_rep_seqs[@]}"; do
	        	IFS=' ' read -r -a record <<< "${all_rep_overrep_seqs["S${state}_${seq}"]}"
	        	record_id="${record[0]}"
	            hits_per_seq=$(wc -l < "Unmapped_seqs/temp_blast_${record_id}.out")
	            total_hits=$((total_hits + hits_per_seq))
	            hits_per_seq_list+=("$hits_per_seq")
	        done

        	mean_hits=$((total_hits / ${#current_classified_rep_seqs[@]}))
        else
        	mean_hits=0
        fi
    else
    	total_hits=0
    	mean_hits=0
    fi

    # ### If the 'Assemblies.tsv' already exists, add a new line:
    # if [[ ! -f "$assemblies_tsv" ]]; then
    #     #        1      2             3             4                   5                6           7         8         9                        10               11          12               13              14                 15                   16           17                 18                19          20         21                22                  23                  24
    #     echo -e "State\tOld_assembly\tNew_assembly\tOrganism_reference\tTaxID_reference\tBLAST_type\tHit_type\tDatabase\tClassification_attempts\tDerivative_seqs\tQuery_seqs\tClassified_seqs\tExplained_seqs\tIncorporated_seqs\tUnincorporated_seqs\tFailed_seqs\tUnclassified_seqs\tUnexplained_seqs\tTotal_hits\tMean_hits\tGenome_expansion\tRetrieved_acc_seqs\tRequested_acc_seqs\tRepresented_overrep_seqs" > "$assemblies_tsv"
    # fi		

	# ### Update the assembly records:
    # #        1         2                3                4                                 5                   6              7            8            9                                    10                  11                  12                                 13                                 14                           15                            16                              17                                    18                                   19             20            21                          22                                23                                24
	# echo -e "${state}\t${old_assembly}\t${new_assembly}\t${organism_reference_underscore}\t${taxid_reference}\t${blast_type}\t${hit_type}\t${blast_db}\t${assigned_classification_attempts}\t${#new_der_seqs[@]}\t${#query_seqs[@]}\t${#current_classified_rep_seqs[@]}\t${#current_explained_rep_seqs[@]}\t${#current_incorp_seqs[@]}\t${#current_unincorp_seqs[@]}\t${#current_failed_rep_seqs[@]}\t${#current_unclassified_rep_seqs[@]}\t${#current_unexplained_rep_seqs[@]}\t${total_hits}\t${mean_hits}\t${genome_expansion_status}\t${#retrieved_subject_acc_ids[@]}\t${#requested_subject_acc_ids[@]}\t${#unique_overrep_seqs_per_assembly[@]}" >> "$assemblies_tsv"

	#                                1        2               3               4                                5                  6             7           8           9                                   10                  11                12                                 13                                14                         15                           16                             17                                   18                                  19  21  23  25  27  29            30           31                         32                               33                               34
	assembly_stats["$old_assembly"]="${state} ${old_assembly} ${new_assembly} ${organism_reference_underscore} ${taxid_reference} ${blast_type} ${hit_type} ${blast_db} ${assigned_classification_attempts} ${#new_der_seqs[@]} ${#query_seqs[@]} ${#current_classified_rep_seqs[@]} ${#current_explained_rep_seqs[@]} ${#current_incorp_seqs[@]} ${#current_unincorp_seqs[@]} ${#current_failed_rep_seqs[@]} ${#current_unclassified_rep_seqs[@]} ${#current_unexplained_rep_seqs[@]} - - - - - - - - - - ${total_hits} ${mean_hits} ${genome_expansion_status} ${#retrieved_subject_acc_ids[@]} ${#requested_subject_acc_ids[@]} ${#unique_overrep_seqs_per_assembly[@]}"

	# Reset the cumulative statistics for every new State
	if [[ ! -v cum_query_seqs_S["$state"] ]]; then
		cum_derivative_seqs_S["$state"]=0
		cum_query_seqs_S["$state"]=0
		cum_classified_rep_seqs_S["$state"]=0
		cum_explained_rep_seqs_S["$state"]=0
		cum_incorp_rep_seqs_S["$state"]=0
		cum_unincorp_rep_seqs_S["$state"]=0
		cum_failed_rep_seqs_S["$state"]=0
		cum_unclassified_rep_seqs_S["$state"]=0
		cum_unexplained_rep_seqs_S["$state"]=0

		cum_classified_reads_S["$state"]=0
		cum_explained_reads_S["$state"]=0
		cum_incorp_reads_S["$state"]=0
		cum_unincorp_reads_S["$state"]=0
		cum_failed_reads_S["$state"]=0
		cum_unclassified_reads_S["$state"]=0
		cum_unexplained_reads_S["$state"]=0

		cum_total_hits_S["$state"]=0
		cum_mean_hits_S["$state"]=0
	fi

	### If CGE Checkpoint >= 1, create 'Assembly_[Assembly].tsv'
    if [[ "$CGE_checkpoint" -ge 1 ]]; then

		# Add the stats to the cumulative arrays-based statistics:
		cum_derivative_seqs_S["$state"]=$((cum_derivative_seqs_S["$state"] + ${#new_der_seqs[@]}))
		cum_query_seqs_S["$state"]=$((cum_query_seqs_S["$state"] + ${#query_seqs[@]}))
		cum_classified_rep_seqs_S["$state"]=$((cum_classified_rep_seqs_S["$state"] + ${#current_classified_rep_seqs[@]}))
		cum_explained_rep_seqs_S["$state"]=$((cum_explained_rep_seqs_S["$state"] + ${#current_explained_rep_seqs[@]}))
		cum_incorp_rep_seqs_S["$state"]=$((cum_incorp_rep_seqs_S["$state"] + ${#current_incorp_seqs[@]}))
		cum_unincorp_rep_seqs_S["$state"]=$((cum_unincorp_rep_seqs_S["$state"] + ${#current_unincorp_seqs[@]}))
		cum_failed_rep_seqs_S["$state"]=$((cum_failed_rep_seqs_S["$state"] + ${#current_failed_rep_seqs[@]}))
		cum_unclassified_rep_seqs_S["$state"]=$((cum_unclassified_rep_seqs_S["$state"] + ${#current_unclassified_rep_seqs[@]}))
		cum_unexplained_rep_seqs_S["$state"]=$((cum_unexplained_rep_seqs_S["$state"] + ${#current_unexplained_rep_seqs[@]}))
		cum_total_hits_S["$state"]=$((cum_total_hits_S["$state"] + total_hits))

		if [[ "${cum_classified_rep_seqs_S["$state"]}" -gt 0 ]]; then
			cum_mean_hits_S["$state"]=$((cum_total_hits_S["$state"] / cum_classified_rep_seqs_S["$state"]))
		else
			cum_mean_hits_S["$state"]=0
		fi
		
		## 2) Per-assembly stats:
		echo "* Creating summary statistics for '${old_assembly}' ... (Assembly_${old_assembly}.tsv & Assemblies.tsv)"

		echo -e "========= Assembly_${old_assembly}.tsv =========" > "$assembly_tsv"
		echo -e "Current_sample\t${sample_fastq}" >> "$assembly_tsv"
	    echo -e "" >> "$assembly_tsv"

	    ## Assembly Stats
	    echo -e "------- Assembly Stats -------" >> "$assembly_tsv"
	    echo -e "State\t${state}" >> "$assembly_tsv"
	    echo -e "Old_assembly_Current\t${old_assembly}" >> "$assembly_tsv"
	    if [[ "$new_assembly" != "-" ]]; then
	    	echo -e "New_assembly\t${new_assembly}" >> "$assembly_tsv"
	        fi
	    echo -e "" >> "$assembly_tsv"

		## BLAST Job Details
		echo -e "------- BLAST Job Details -------" >> "$assembly_tsv"
		echo -e "Organism_reference\t${organism_reference_underscore}" >> "$assembly_tsv"
		echo -e "TaxID_reference\t${taxid_reference}" >> "$assembly_tsv"
		echo -e "BLAST_type\t${blast_type}" >> "$assembly_tsv"
		echo -e "Hit_type\t${hit_type}" >> "$assembly_tsv"
		echo -e "Database\t${blast_db}" >> "$assembly_tsv"
		echo -e "Classification_attempts\t${assigned_classification_attempts}" >> "$assembly_tsv"
		echo -e "" >> "$assembly_tsv"

		## Classification & Hits
		echo -e "------- Classification & Hits -------" >> "$assembly_tsv"
		echo -e "Derivative_seqs\t${#new_der_seqs[@]}" >> "$assembly_tsv"
		echo -e "Query_seqs\t${#query_seqs[@]}" >> "$assembly_tsv"
		echo -e "Classified_seqs\t${#current_classified_rep_seqs[@]}" >> "$assembly_tsv"

		if [[ "$CGE_checkpoint" -eq 1 ]]; then
			echo -e ">> There are no classified sequences and no hits in Assembly #${old_assembly}!"

		elif [[ "$CGE_checkpoint" -ge 2 ]]; then
			if [[ "$CGE_checkpoint" -ge 3 ]]; then
				echo -e "Explained_seqs\t${#current_explained_rep_seqs[@]}" >> "$assembly_tsv"
			fi

			if [[ "$CGE_checkpoint" -eq 4 ]]; then
			    echo -e "Incorporated_seqs\t${#current_incorp_seqs[@]}" >> "$assembly_tsv"
			    echo -e "Unincorporated_seqs\t${#current_unincorp_seqs[@]}" >> "$assembly_tsv"
			fi

			if [[ "$CGE_checkpoint" -ge 3 ]]; then
				echo -e "Failed_seqs\t${#current_failed_rep_seqs[@]}" >> "$assembly_tsv"
				echo -e "Unclassified_seqs\t${#current_unclassified_rep_seqs[@]}" >> "$assembly_tsv"
				echo -e "Unexplained_seqs\t${#current_unexplained_rep_seqs[@]}" >> "$assembly_tsv"
			fi

			echo -e "" >> "$assembly_tsv"
			echo -e "Total_hits\t${total_hits}" >> "$assembly_tsv"
			echo -e "Mean_hits\t${mean_hits}" >> "$assembly_tsv"
			echo -e "" >> "$assembly_tsv"
			echo -e "Per-query sequence hits:" >> "$assembly_tsv"
			echo -e "Query_ID\tSequence\tHits" >> "$assembly_tsv"

			i=0
			for seq in "${current_classified_rep_seqs[@]}"; do 
			    IFS=' ' read -r -a record <<< "${all_rep_overrep_seqs["S${state}_${seq}"]}"
			    record_id="${record[0]}"
			    echo -e "Sequence_${record_id}\t${seq}\t${hits_per_seq_list[$i]}" >> "$assembly_tsv"
			    ((i++))
		    done

			echo -e "" >> "$assembly_tsv"

			if [[ "$CGE_checkpoint" -eq 4 ]]; then
		    	## Accession Sequences & Genome Expansion
			    echo -e "------- Accession Sequences & Genome Expansion -------" >> "$assembly_tsv"
			    echo -e "Genome_expansion\t${genome_expansion_status}" >> "$assembly_tsv"
			    echo -e "Requested_acc_seqs\t${#requested_subject_acc_ids[@]}" >> "$assembly_tsv"
			    echo -e "Retrieved_acc_seqs\t${#retrieved_subject_acc_ids[@]}" >> "$assembly_tsv"

			    if [[ "$genome_expansion_status" == "Enabled" ]]; then
				    echo -e "" >> "$assembly_tsv"
				    echo -e "Per-accession sequences:" >> "$assembly_tsv"
				    echo -e "Acc_seq\tAcc_length[bp]" >> "$assembly_tsv"

					for i in "${!retrieved_subject_acc_ids[@]}"; do
						echo -e "${retrieved_subject_acc_ids[$i]}\t${original_seq_lengths[$i]}" >> "$assembly_tsv"
					done
				fi
  
				echo -e "" >> "$assembly_tsv"
			    echo -e "Represented_overrep_seqs\t${#unique_overrep_seqs_per_assembly[@]}" >> "$assembly_tsv"
			    echo -e "Represented overrepresented sequences per assembly:" >> "$assembly_tsv"
			    echo -e "Represented_overrep_seq\tRecord_ID" >> "$assembly_tsv"
			        
			    for seq in "${unique_overrep_seqs_per_assembly[@]}"; do
			    	IFS=' ' read -r -a record <<< "${all_rep_overrep_seqs["S${state}_${seq}"]}"
			    	record_id="${record[0]}"
		        	echo -e "${seq}\t${record_id}" >> "$assembly_tsv"
				done
			fi
		fi
	else
		echo "* Assembly #${old_assembly} won't be used to create summary statistics (Assembly_${old_assembly}.tsv)"
		echo "  because there is not enough data and stats about this assembly. It will be skipped."
	fi

	if [[ "$CGE_checkpoint" -ge 1 ]]; then

		echo ""
		echo "====================== Classification & Genome Expansion is Complete! ======================"
		echo "Current sample: ${sample_fastq}"

	    ## Assembly Stats
	    echo ""
	    echo "------- Assembly Stats -------"
	    echo "State (Current): #${state}"

		if [[ "$new_assembly" != "S0_G0" ]]; then
	    	echo "Old assembly (Current): ${old_assembly}"
		fi
	    
	    if [[ "$new_assembly" != "-" ]]; then
	    	echo "New assembly: ${new_assembly}"
	    else
	    	echo "^^ ${old_assembly} is the Terminating Assembly for State #${state}!"
	    fi
	    
	    ## BLAST Job Details
	    echo ""
	    echo "------- BLAST Job Details -------"
	    if [[ "$organism_reference_underscore" == "All" ]]; then
	    	echo "Organism reference: ${organism_reference_underscore} >> Non-organism specific search"
	    else
	    	echo "Organism reference: ${organism_reference_underscore} (${taxid_reference}) >> Organism-specific search"
	    fi
	    echo "BLAST type: ${blast_type}"
	    echo "Database: ${blast_db}"
	    echo "Hit type: ${hit_type}"
	    echo "Classification attempt(s): ${assigned_classification_attempts}"

	    ## Classification & Hits
	    echo ""
	    echo "------- Classification & Hits -------"
	    echo "### Per Assembly (Current: #${old_assembly}) ###"
	    echo " Derivative sequences:           ${#new_der_seqs[@]}"
	    echo " Query sequences:                ${#query_seqs[@]}"
	    echo "   Classified sequences:         ${#current_classified_rep_seqs[@]}"
	    echo "     Explained sequences:        ${#current_explained_rep_seqs[@]}"
	    echo "       Incorporated sequences:   ${#current_incorp_seqs[@]}"
	    echo "       Unincorporated sequences: ${#current_unincorp_seqs[@]}"
	    echo ""
	    echo "   FAILED sequences:             ${#current_failed_rep_seqs[@]}"
	    echo "     Unclassified sequences:     ${#current_unclassified_rep_seqs[@]}"
	    echo "     Unexplained sequences:      ${#current_unexplained_rep_seqs[@]}"
	    echo ""
	   	echo "Total hits:                      ${total_hits}"
	   	echo "Mean hits:                       ${mean_hits}"
	   	echo ""
	   	echo "Per-query sequence hits:"
	   	echo "Query_ID  Sequence  Hits"
		        
		i=0
		for seq in "${current_classified_rep_seqs[@]}"; do 
			IFS=' ' read -r -a record <<< "${all_rep_overrep_seqs["S${state}_${seq}"]}"
	   		record_id="${record[0]}"
	    	echo "Sequence_${record_id}  ${seq}  ${hits_per_seq_list[$i]}"
			((i++))
	    done

	    echo ""

	    echo "### Cumulative Overview (State #${state}) ###"
	    echo " Derivative sequences:           ${cum_derivative_seqs_S["$state"]}"
	    echo " Query sequences:                ${cum_query_seqs_S["$state"]}"
	    echo "   Classified sequences:         ${cum_classified_rep_seqs_S["$state"]} "
	    echo "     Explained sequences:        ${cum_explained_rep_seqs_S["$state"]}"
	    echo "       Incorporated sequences:   ${cum_incorp_rep_seqs_S["$state"]}"
	    echo "       Unincorporated sequences: ${cum_unincorp_rep_seqs_S["$state"]}"
	    echo ""
	    echo "   FAILED sequences:             ${cum_failed_rep_seqs_S["$state"]}"
	    echo "     Unclassified sequences:     ${cum_unclassified_rep_seqs_S["$state"]}"
	    echo "     Unexplained sequences:      ${cum_unexplained_rep_seqs_S["$state"]}"
	    echo ""
	   	echo " Total hits:                     ${cum_total_hits_S["$state"]}"
	   	echo " Mean hits:                      ${cum_mean_hits_S["$state"]}"
	    echo ""
		echo "Key:"
		echo " Query sequences = All representatives that were submitted to BLAST as queries, containing:"
		echo "   Classified sequences = Sequences that received at least one hit, containing:"
		echo "     Explained sequences = Classified sequences that PASSED the hit filters, containing:"
		echo "       Incorporated sequences = Sequences that are contained by contigs that form a genome"
		echo "       Unincorporated sequences = Sequences that are not contained by contigs"
		echo ""
		echo "   FAILED sequences, containing:"
		echo "     Unclassified sequences = Sequences that FAILED to receive hits"
		echo "     Unexplained sequences = Sequences that FAILED to either to receive hits or PASS the hit filters."
		echo ""
		echo " Total hits = Total number of BLAST accessions that match to a classified overrepresented sequence"
		echo " Mean hits = Mean number of BLAST accessions per classified overrepresented sequence"

	    ## Accession Sequences & Genome Expansion
	    echo "------- Accession Sequences & Genome Expansion -------"
	    echo "Genome expansion: ${genome_expansion_status}"
	    echo "${#retrieved_subject_acc_ids[@]}/${#requested_subject_acc_ids[@]} accession sequence(s) retrieved & genome-incorporated, containing:"
	    
	    if [[ "$genome_expansion_status" == "Enabled" ]]; then
		    for i in "${!retrieved_subject_acc_ids[@]}"; do
		    	echo " * ${retrieved_subject_acc_ids[$i]} [${original_seq_lengths[$i]}bp]"
		    done
	    fi

	    echo ""
	    if [[ "${#unique_overrep_seqs_per_assembly[@]}" -gt 0 ]]; then
		    echo "NEW assembly #${new_assembly} is represented by ${#unique_overrep_seqs_per_assembly[@]} overrepresented sequence(s):"
		    for seq in "${unique_overrep_seqs_per_assembly[@]}"; do
				IFS=' ' read -r -a record <<< "${all_rep_overrep_seqs["S${state}_${seq}"]}"
		   		record_id="${record[0]}"
		        echo "  * ${seq} - RecordID #${record_id}"
			done
		fi

		echo ""
		echo "============================================================================================"
	fi

}

Sample_Processing_And_Validation() {

    # Revised (Unexplained_reads.fastq):
    # Create a pattern that is based on the array of overrepresented sequences.
    # With this pattern, the space-separated array is converted to a string while being separated by "|" (pipe)
    # Search for any sequences by the OR-string pattern (using grep -Ev), and invert the match.
    # Retrieves all reads that do NOT contain any of the sequences in the pattern,
    # resulting in a FASTQ without any of the overrepresented sequences

    echo ""
    echo "============== Running Sample Processing & Validation Analysis =============="
    echo "Current sample: '${sample}'"
    echo "Progress: Sample #${sample_count} (out of ${#fastq_inputs[@]} sample(s))"
    echo "============================================================================="
    echo ""

    # Go to the sample directory
    cd "${sample_root_path}/${sample}"

    unset fqQ_total_counts
    unset fqO_freq_read_len
    unset fqO_counts_freq_read_len
    unset fqQ_per_freq_read_len
    unset fastq_search_patterns

    unset sample_genome_output_stats

    declare -A fqQ_total_counts
    declare -A fqO_freq_read_len
    declare -A fqO_counts_freq_read_len
    declare -A fqQ_per_freq_read_len
    declare -A fastq_search_patterns

    declare -A sample_genome_output_stats

    fastq_outputs=()

    #### =======================================================================
    #### SUBSECTION 1: Extract the unmapped FASTQ reads based on the records
    #### =======================================================================

    ### Validate Preprocessing-related FASTQ files:

    echo "Step 1/4 >> Checking Preprocessed FASTQ files for validation..."

    if [[ -f "${sample_root_path}/${sample}/outputs/Unmapped_proccessed.out.mate1" ]]; then
    	fastq="Unmapped_proccessed.out.mate1"
		fastq_outputs+=("$fastq")
		fastq_search_patterns["$fastq"]="Primary STAR unmapped FASTQ after Preprocessing"	
		echo "* Found 'Unmapped_proccessed.out.mate1' and queued for FASTQ validation"
    fi

	if [[ "${#rulenames_of_suspected_sources_array[@]}" -gt 0 ]]; then
		for rule_name in "${rulenames_of_suspected_sources_array[@]}"; do
			fastq="Unmapped_suspected_${rule_name}.fastq"
			if [[ -f "${sample_root_path}/${sample}/outputs/${fastq}" ]]; then
				fastq_outputs+=("$fastq")
				fastq_search_patterns["$fastq"]="Classified as suspected '$rule_name' source"
				echo "* Found '$fastq' and queued for FASTQ validation"
			fi
		done
		echo ""
	fi

    ### Validate Mapped and Unmapped-related FASTQ files:

    if [[ "$produce_mapped_reads_fastq" == true ]]; then
    	echo "Step 1/4 >> Gathering and merging mapped reads from FASTQs across different assemblies..."
    	echo "            This process will also include the concatenation of genome-specific BAM files..."

		for (( i = 0; i <= state; i++ )); do

		    fastq="Mapped_S${i}.fastq"
		    bam="Mapped_S${i}.bam"

		    bam_files_merged_per_state=() # This array stores all BAM files that pertain to a specific State
		    fastq_files_merged_per_state=()
		    assemblies_merged_per_state=()

		    echo "Scanning mapped reads in State #${i}..."

		    # Process the mapped reads
			for assembly in "${assemblies_list[@]}"; do

				# Make sure that the assembly:
				# - Is genome-based
				# - Pertains to the same classification State
				# - Contains both files:
				#   - "Mapped.fastq"
				#   - "Aligned.sortedByCoord.out.bam"
				# - "Mapped.fastq" is not empty (using "-s" parameter)
				if [[ "$assembly" == *"S${i}_G"* && -s "${assembly}/STAR_Align/Mapped.fastq" && -f "${assembly}/STAR_Align/Mapped.fastq" && -f "${assembly}/STAR_Align/Aligned.sortedByCoord.out.bam" ]]; then
					## FASTQs & BAMs extraction:
					fastq_files_merged_per_state+=("${assembly}/STAR_Align/Mapped.fastq")
					bam_files_merged_per_state+=("${assembly}/STAR_Align/Aligned.sortedByCoord.out.bam")
					assemblies_merged_per_state+=("$assembly")
					echo "* Found mapped reads from Assembly #${assembly}; they will be merged to: '${fastq}' and '${bam}'"
				fi
			done

			# Process the BAM files (representing the mapped reads)
			if [[ "${#fastq_files_merged_per_state[@]}" -gt 0 && "${#bam_files_merged_per_state[@]}" -gt 0 ]]; then

				# The merging is based on an expanding array to separate elements (each one is a specific FASTQ/BAM path)

				### Merge BAM files:
				samtools merge "outputs/Mapped_S${i}_unsorted.bam" "${bam_files_merged_per_state[@]}"

				# Sort the result
				samtools sort -@ "$STAR_Align_runThreadN" -m 2G -o "outputs/${bam}" "outputs/Mapped_S${i}_unsorted.bam"
				rm "outputs/Mapped_S${i}_unsorted.bam"

				### Merge FASTQ files:
				cat "${fastq_files_merged_per_state[@]}" > "outputs/${fastq}"

				# Add the FASTQ to the fastq outputs list:
				fastq_outputs+=("$fastq")
				assemblies_merged_per_state_pattern=$(IFS=','; echo "${assemblies_merged_per_state[*]}")
				fastq_search_patterns["$fastq"]="Mapped reads across ${#assemblies_merged_per_state[@]} assemblies in State #${i} [${assemblies_merged_per_state_pattern}]"

				echo "* Successfully merged reads [${#fastq_files_merged_per_state[@]} FASTQ(s) and ${#bam_files_merged_per_state[@]} BAM(s)] to '$fastq' and '$bam'"
				echo "  Order of merged assemblies:"
				for i_assembly in "${!assemblies_merged_per_state[@]}"; do
					echo "  [$((i_assembly + 1))] ${assemblies_merged_per_state[$i_assembly]}"
				done

			else
				echo "* There are no mapped FASTQ or BAM files in State #${i}, because it doesn't contain genome-based assemblies." 
				echo "  Skipping the scan for this state..."
			fi

		done

    fi

    if [[ "$produce_unmapped_reads_fastq" == true ]]; then

	    echo "Step 1/4 >> Gathering and merging unmapped reads from FASTQs across different assemblies..."

	    # (1) Extract the Unmapped reads from across all genome-based assemblies
		for assembly in "${assemblies_list[@]}"; do

			# Make sure that the assembly:
			# - Is genome-based
			# - Contains "Unmapped.out.mate1"
			if [[ "$assembly" == *"G"* && -f "${assembly}/STAR_Align/Unmapped.out.mate1" ]]; then
				if [[ "$assembly" != "$last_genome_assemblyID" ]]; then
					fastq="Unmapped_${assembly}.fastq"
				else
					fastq="Unmapped.final_${assembly}.fastq"
				fi

				cat "${assembly}/STAR_Align/Unmapped.out.mate1" > "outputs/${fastq}"
				fastq_outputs+=("$fastq")
				fastq_search_patterns["$fastq"]="Unmapped reads from Assembly #${assembly}"
				
				echo "* Extracted unmapped reads from '$fastq' and copied them to outputs."
			fi
		done

		# Make sure that:
		# - Difference between assemblies is 1
		# - Last-assembly is protein-based
		# - Last-genome-based assembly is genome-based

		# (2) Extract the Unmapped and unexplained reads based on the last genome-based assembly
		
		# To do so, we used the following approach:
		# A. Read the last based-genome assembly 
		# B. Read the cumulative overrepresented sequences that:
		#    - pertain to the last assembly
		#    - flagged as UNEXPLAINED		
		#    - Apply the parameter '-d' to select all derivatives that satisfy a min % overlap to
		#      one representative or more.
		# C. Extract the subset of reads that satisfy condition (B)

		diff_in_assemblies=$((i_last_assemblyID - i_last_genome_assemblyID))

		if [[ "$diff_in_assemblies" -eq 1 && "$last_assemblyID" != *"G"* && "$last_genome_assemblyID" == *"G"* ]]; then

			fastq="Unmapped_${last_assemblyID}.fastq"

			echo ""
			echo "* Assembly #${last_assemblyID} (protein-based) is the last successor to the last genome-based assembly #${last_genome_assemblyID}."
			echo "  Given that, CURATE will create '${fastq}' based on processing the following data:"
			echo "  * 'Unmapped_${last_genome_assemblyID}.fastq' - Unmapped reads from Assembly #${last_genome_assemblyID}"
			echo "  * 'rep_records.tsv' - Representative sequences from Assembly #${last_assemblyID}"

			if [[ "$min_derivatives_overlap_per" -lt 100 ]]; then
				echo "  * 'der_records.tsv' - Derivative sequences from Assembly #${last_assemblyID}"
				echo "    ^^ Min derivatives overlap percentage [-d] is set to ${min_derivatives_overlap_per}% [< 100%]"
			fi

			echo ""
			echo "Retrieving the FAILED overrepresented sequences that are associated with Assembly #${last_assemblyID}..."

			## Retrieve the data
			last_assembly_unexplained_rep_seqs=()
			last_assembly_unexplained_der_seqs=()

			for rep_seq_id in "${!all_rep_overrep_seqs[@]}"; do
				IFS=' ' read -r -a rep_record <<< "${all_rep_overrep_seqs[$rep_seq_id]}"

				# Make sure that:
				# - The state of the iterable record matches the last assembly              (Index 2)
				# - Explained status of the iterable record is FALSE (Failed sequences)     (Index 6)
				if [[ "${rep_record[2]}" == "$last_assemblyID" && "${rep_record[6]}" == "FALSE" ]]; then
					rep_seq="${rep_record[1]}"
					rep_seq_len="${#rep_seq}"
					rep_record_id="${rep_record[0]}"
					last_assembly_unexplained_rep_seqs+=("$rep_seq")

					echo "* ${rep_seq} [RecordID #${rep_record_id}, Assembly #${last_assemblyID}] is a FAILED representative"

					for der_seq_id in "${!all_der_overrep_records[@]}"; do
						IFS=' ' read -r -a der_record <<< "${all_der_overrep_records[$der_seq_id]}"
						der_seq="${der_record[1]}"
						der_seq_len="${#der_seq}"
						der_record_id="${der_record[0]}"

						# Make sure that:
						# - The state of the iterable record matches the last assembly (Index 2)
						# - Representative contains the derivative
						# - Derivative is at least X% (pre-defined) of the representative length

						length_ratio_per=$((der_seq_len * 100 / rep_seq_len)) ## (Derivative length / Representative length * 100)

						if [[ "${der_record[2]}" == "$last_assemblyID" ]] && [[ "$rep_seq" == *"$der_seq"* ]] && (( length_ratio_per >= min_derivatives_overlap_per )); then

							# Iterate over the unexplained derivative records list of the last assembly 
							# and add only derivatives that are not on the list:
							der_seq_exists=false
							for existing_der_seq in "${last_assembly_unexplained_der_seqs[@]}"; do
								if [[ "$der_seq" == "$existing_der_seq" ]]; then
									der_seq_exists=true
									break
								fi
							done

							if [[ "$der_seq_exists" == false ]]; then
								last_assembly_unexplained_der_seqs+=("$der_seq")
								
							fi

							echo "  * ${der_seq} [RecordID #${der_record_id}, #${last_assemblyID}] is a FAILED derivative; ${length_ratio_per}% overlap to representative [>=${min_derivatives_overlap_per}%]"

						fi
					done
				fi
			done

			last_assembly_unexplained_combined_seqs=("${last_assembly_unexplained_rep_seqs[@]}" "${last_assembly_unexplained_der_seqs[@]}")
			
			if [[ "${#last_assembly_unexplained_combined_seqs[@]}" -gt 0 ]]; then
				echo ""
				echo "* Retrieved ${#last_assembly_unexplained_combined_seqs[@]} FAILED overrepresented sequences that pertain to Assembly #${last_assemblyID}."
				echo "  They contain:"
				echo "    ${#last_assembly_unexplained_rep_seqs[@]} FAILED representatives"
				echo "    ${#last_assembly_unexplained_der_seqs[@]} FAILED derivatives"
				echo ""

		    	last_assembly_unexplained_combined_seqs_pattern=$(IFS='|'; echo "${last_assembly_unexplained_combined_seqs[*]}")

		    	fastq_outputs+=("$fastq")
		    	fastq_search_patterns["$fastq"]="Assembly ${last_genome_assemblyID}'s Unmapped reads; containing ${#last_assembly_unexplained_combined_seqs[@]} FAILED overrepresented sequences (${#last_assembly_unexplained_rep_seqs[@]} representatives & ${#last_assembly_unexplained_der_seqs[@]} derivatives (Min derivatives overlap [-d] = ${min_derivatives_overlap_per}%)"

			    awk -v pattern="$last_assembly_unexplained_combined_seqs_pattern" '
				NR % 4 == 1 { header = $0 }
				NR % 4 == 2 { read_seq = $0; matched = ($0 ~ pattern) }
				NR % 4 == 3 { plus = $0 }
				NR % 4 == 0 { quality = $0; if (matched) print header RS read_seq RS plus RS quality }
				' "outputs/Unmapped.final_${last_genome_assemblyID}.fastq" > "outputs/${fastq}"

				echo "* Extracted unmapped reads based on these sequences from the last genome-based assembly #${last_genome_assemblyID}..."
				echo "    Extracted from: 'outputs/Unmapped.final_${last_genome_assemblyID}.fastq'"
				echo "    To: 'outputs/${fastq}'"
			else
				echo "* Last assembly #${last_assemblyID} doesn't have any overrepresented sequence records (representatives or derivatives)."
				echo "  Therefore, '${fastq}' won't be created."
			fi
		fi

		echo ""
	    echo "Step 1/4 >> Done!"
	else
		echo "Step 1/4 >> Skipped FASTQ reads processing because permissions to create mapped and unmapped FASTQ outputs were not granted."
    fi

    ### =====================================================================
    ### SUBSECTION 2: FASTQs Reads Validation
    ### =====================================================================

    if [[ "${#fastq_outputs[@]}" -gt 0 ]]; then

    	echo ""
	    echo "Step 2/4 >> Validating ${#fastq_outputs[@]} FASTQ output file(s) ..."
	    echo ""

	    ### 1) FASTQs Validation
		
		echo "=================== FASTQs & Read Counts Validation ==================="
		echo ""
		i=0
		for fastq in "${fastq_outputs[@]}"; do

			((i++))

			echo "### [$i] ${fastq} ###" 

			# Calculate the statistics of read counts
			fqQ_total_counts["$fastq"]=$(cat "outputs/${fastq}" | wc -l | awk '{print $1 / 4}')
			fqO_freq_read_len["$fastq"]=$(awk 'NR % 4 == 2 {print length($1)}' "outputs/${fastq}" | sort | uniq -c | sort -nr | head -1 | awk '{print $2}')
			fqO_counts_freq_read_len["$fastq"]=$(awk 'NR % 4 == 2 {print length($1)}' "outputs/${fastq}" | sort | uniq -c | sort -nr | head -1 | awk '{print $1}')
			fqQ_per_freq_read_len["$fastq"]=$(( 100 * fqO_counts_freq_read_len["$fastq"] / fqQ_total_counts["$fastq"] ))

			echo " * ${fqQ_total_counts["$fastq"]} total reads"
			echo "   * ${fqQ_per_freq_read_len["$fastq"]}% (${fqO_counts_freq_read_len["$fastq"]}/${fqQ_total_counts["$fastq"]}) at ${fqO_freq_read_len["$fastq"]} bp."
			echo "   * Search pattern: ${fastq_search_patterns[$fastq]}"

		done
		echo "======================================================================="
		echo ""
	
	else
		echo "Step 2/4 >> Skipped reads count validation since there are no FASTQ outputs."
	fi
		
	### 2) FastQC analysis

	# FastQC analysis depends on the basic Mapped and Unmapped fastq output files.
	# At least one of them should be created.
	if [[ "${#fastq_outputs[@]}" -gt 0 ]]; then

		# If FastQC analysis is enabled by the user input
		if [[ "$final_fastqc_analysis" == true ]]; then
			echo "Step 2/4 >> FastQC analysis for the FASTQ outputs is Enabled!"
			echo "The following file(s) will now undergo FastQC:"
			for fastq in "${fastq_outputs[@]}"; do
				echo "- $fastq"
			done

			i=0
			mkdir -p outputs/fastQC_outputs
			for fastq in "${fastq_outputs[@]}"; do
				i=$((i + 1))
				echo "Info >> Starting FastQC analysis for '${fastq}'... (Progress: ${i}/${#fastq_outputs[@]}"
				fastqc -o "outputs/fastQC_outputs" -t 2 "outputs/${fastq}"
			done
			echo "Step 2/4 >> FastQC analysis for the Unmapped FASTQ(s) is complete!"
		else
			echo "Step 2/4 >> FastQC analysis for the FASTQ outputs is Disabled! Therefore, this step will be skipped."
		fi
	else
		echo "Step 2/4 >> Skipped FastQC analysis since there are no FASTQ outputs"
	fi
	
    #### =======================================================================
    #### SUBSECTION 3.3: Reconstruct the Sample-specific Final Genome (FASTA + GFF3)
    #### =======================================================================

    ### NEW VERSION:

##gff-version 3
##sequence-region   CP199747.1 6181636
##sequence-region   OX439030.1 97324981
#!genome-build CURATE-built Metagenome Reference
#!genome-version S1_G1
#!genome-date 2026-04
# CP199747.1	.	exon	1	6181636	.	-	.	ID=gene_CP199747.1;Name=hypothetical_gene_CP199747.1
# OX439030.1	.	exon	1	97324981	.	-	.	ID=gene_OX439030.1;Name=hypothetical_gene_OX439030.1

	if [[ "$produce_sample_specific_genome_contigs" == true || "$produce_sample_specific_final_genome" == true ]]; then

		echo "Step 3/4 >> Producing genome outputs... Here's what will be made based on the user-inputs:"

		sample_genome_output_types=()
		sample_genome_outputs=()

		if [[ "$produce_sample_specific_final_genome" == true ]]; then
			sample_genome_output_types+=("Final")
			echo ">> Final-based genome outputs (including origin genome - S0_G0)"
		fi

		if [[ "$produce_sample_specific_genome_contigs" == true ]]; then
			sample_genome_output_types+=("Contigs")
			echo ">> Contigs-based genome outputs"
		fi

		echo ""

		for (( i = 0; i <= state; i++ )); do

			echo "* Scanning for sequences and annotations in State #${i}..."

			for req_type in "${sample_genome_output_types[@]}"; do

				if [[ "$i" -gt 0 && "$req_type" == "Final" ]]; then
					echo "* State #${i} cannot have a Final-based genome output; it will be skipped..."
					continue
				fi

				fasta_list_to_concatenate=()
				gff3_list_to_concatenate=()

				for assembly in "${assemblies_list[@]}"; do

					if [[ "$assembly" == *"S${i}"* ]]; then

		    			IFS=' ' read -r -a as_r <<< "${assembly_stats["$assembly"]}"
		    			organism_underscore_iterable="${as_r[3]}"

					    if [[ "$assembly" == "S0_G0" && "$req_type" == "Final" ]]; then
					    	fasta_iterable_path="$set_original_genome_fasta_path/$fasta_input"
					    	gff3_iterable_path="$set_original_genome_gff3_path/$gff3_input"
					    else
						    fasta_iterable_path="${assembly}/Genome/${organism_underscore_iterable}_${assembly}.fasta"
							gff3_iterable_path="${assembly}/Genome/${organism_underscore_iterable}_${assembly}.gff3"
			    		fi
			    		
			    		if [[ -f "$fasta_iterable_path" && -f "$gff3_iterable_path" ]]; then
				    		fasta_list_to_concatenate+=("$fasta_iterable_path")
				    		gff3_list_to_concatenate+=("$gff3_iterable_path")
				    		echo "* Genome #${assembly} will be used to produce State #${i}'s ${req_type}-based genome output."
				    	fi	
			    	fi

		    	done

		    	if [[ "${#fasta_list_to_concatenate[@]}" -gt 0 && "${#gff3_list_to_concatenate[@]}" -gt 0 ]]; then
		    		
		    		genome_output_name="${organism_underscore_iterable}_S${i}_${req_type}"
		    		fasta_output_path="outputs/${genome_output_name}.fasta"
		    		gff3_output_path="outputs/${genome_output_name}.gff3"

		    		sample_genome_outputs+=("$genome_output_name")

		    		### Create FASTA output:
		    		cat "${fasta_list_to_concatenate[@]}" > "$fasta_output_path"

		    		### Create GFF3 output:

		    		# Part A: GFF3-version (header)
		    		echo -e "##gff-version 3" > "$gff3_output_path"

		    		# Part B: Sequence regions 
		    		for iterable_path in "${gff3_list_to_concatenate[@]}"; do
		    			grep "^##sequence-region" "$iterable_path" >> "$gff3_output_path"
		    		done

		    		# Part C: Metadata
					echo -e "#!genome-build CURATE-built ${organism_underscore_iterable} Reference ${req_type}" >> "$gff3_output_path"
					echo -e "#!genome-version ${req_type}-based genome [State #${i}]" >> "$gff3_output_path"
			    	echo -e "#!genome-date $(date +%Y-%m)" >> "$gff3_output_path"

			    	# Part D: Annotations
		    		for iterable_path in "${gff3_list_to_concatenate[@]}"; do
		    			grep -v "^#" "$iterable_path" >> "$gff3_output_path"
		    		done

		    		echo "* Created a new ${req_type}-based genome (FASTA & GFF3) - '$genome_output_name'"
					echo "    ${req_type} FASTA: '$fasta_output_path'"
					echo "    ${req_type} GFF3:  '$gff3_output_path'"
				else
					echo "* Skipping State #${i} because it has no genome-based assemblies..."
		    	fi
		    done

		    ### Stop at the last state
		    if [[ "$i" -eq "$state" ]]; then
		    	break
		    fi

		done

	fi

	### =====================================================================
    ### SUBSECTION 3.4: Genome Outputs Validation
    ### =====================================================================

	### NEW VERSION:

	if [[ "${#sample_genome_outputs[@]}" -gt 0 ]]; then

		echo ""
		echo "-------------------------- Validating Genome Outputs --------------------------"
		echo "Total genome outputs: ${#sample_genome_outputs[@]}"
		echo "Total genome output files: $(( ${#sample_genome_outputs[@]} * 2 ))"

	    for iterable_genome in "${sample_genome_outputs[@]}"; do

	    	fasta_iterable_output="outputs/${iterable_genome}.fasta"
	    	gff3_iterable_output="outputs/${iterable_genome}.gff3"

	    	# Find all accessions in the FASTA, sort them, and find unique values
			readarray -t fasta_acc_array < <(awk '/^>/ {sub(/^>/, ""); print $1}' "$fasta_iterable_output" | sort -u)

			# Find all accessions in the GFF3
			# Then - sort them and find unique values
			readarray -t gff3_acc_array < <(awk '$0 !~ /^#/ {print $1}' "$gff3_iterable_output")
			readarray -t gff3_acc_unique_array < <(printf "%s\n" "${gff3_acc_array[@]}" | sort -u)

			cum_acc_array=("${fasta_acc_array[@]}" "${gff3_acc_unique_array[@]}")
			cum_acc_count=$(printf "%s\n" "${cum_acc_array[@]}" | sort -u | wc -l)

	    	gap_acc_count=$(( cum_acc_count - ${#fasta_acc_array[@]} ))

	    	                                                #0                     #1                    #2                           #3
			sample_genome_output_stats["$iterable_genome"]="${#fasta_acc_array[@]} ${#gff3_acc_array[@]} ${#gff3_acc_unique_array[@]} ${gap_acc_count}"

	    	echo ""
	    	echo "## ${iterable_genome} ##"

	    	if [ "$gap_acc_count" -eq 0 ]; then
	    		echo " * Passed! No gaps - all FASTA accessions contain all GFF3 accessions as expected."
	    	else
	    		echo " * Failed! GFF3 has introduced an unexpected gap of ${gap_acc_count} accessions."
	    		echo "   Please investigate this manually."
	    	fi

	    	echo ""
	    	echo "  FASTA: ${#fasta_acc_array[@]} accessions (sequences)"
	    	echo "  GFF3:  ${#gff3_acc_unique_array[@]} unique accessions (annotations)"
	    	echo "         ${#gff3_acc_array[@]} total accessions (annotations)"

	    done

		echo "-------------------------------------------------------------------------------"

	else
		echo "Step 4/4 >> Skipping genome outputs validation (since there are no genome outputs to work on.)"
	fi

    ### ======================================================================
    ### SUBSECTION 3.5: Create TSV reports
    ### ======================================================================

    echo ""
    echo "* Working on the sample output reports..."

	### ==================================
    ### (1) Create "fastq_outputs.tsv" 
	### ==================================

	if [[ "${#fastq_outputs[@]}" -gt 0 ]]; then
		echo -e "Count\tFASTQ_output\tReads_count\tMost_freq_length\tReads_count_freq_len\tReads_per_freq_len\tSearch_pattern" > outputs/fastq_outputs.tsv
		i=0
		for fastq in "${fastq_outputs[@]}"; do
		    ((i++))
		    #        #1    #2        #3                             #4                              #5                                     #6                                  #7
		    echo -e "${i}\t${fastq}\t${fqQ_total_counts["$fastq"]}\t${fqO_freq_read_len["$fastq"]}\t${fqO_counts_freq_read_len["$fastq"]}\t${fqQ_per_freq_read_len["$fastq"]}\t${fastq_search_patterns[$fastq]}" >> outputs/fastq_outputs.tsv
		done
	fi

	### ==================================
	### (2) Create "rep_records.tsv"
	### ==================================

	    # Unmapped sequence records TSV:
	         #1         #2           #3               #4                   #5                     #6         #7         #8            #9            #10      #11         #12       #13         #14             #15               #16             #17       #18      #19        #20                     #21
	echo -e "Record_ID\tOverrep_seq\tOrigin_assembly\tClassified_assembly\tCollapsed_derivatives\tFrequency\tExplained\tIncorporated\tQuery_length\tAttempt\tHit_acc_ID\tHit_type\tHit_source\tHit_acc_length\tAlignment_length\tQuery_coverage\tIdentity\tE_value\tBit_score\tHit_organism_reference\tHit_subject" > outputs/rep_records.tsv

	# Because keys in dictionary are not ordered, we execute a nested loop to reorder the overrepresented
	# sequences based on their record ID number:

	# Iterate over the records (dictionary keys) of the overrepresented sequences:
	# - Access each sequence record, and convert it to a tab-separated format
	# - Sort the records numerically - based on the first field (-k1) [= the first whitespace-separated word in each line]
	# - Output the sorted output to "rep_records.tsv"
	for rep_seq_id in "${!all_rep_overrep_seqs[@]}"; do
		tab_separated_record=$(echo "${all_rep_overrep_seqs[$rep_seq_id]}" | tr ' ' '\t')
	    echo "$tab_separated_record"
	done | sort -nk1 >> outputs/rep_records.tsv

	### ==================================
	### (3) Create "der_records.tsv"
	### ==================================

	         #1        #2           #3               #4                      #5
	echo -e "Record_ID\tOverrep_seq\tOrigin_assembly\tRepresentatives_count\tFrequency" > outputs/der_records.tsv

	for seq_id in "${!all_der_overrep_records[@]}"; do
		tab_separated_record=$(echo "${all_der_overrep_records[$seq_id]}" | tr ' ' '\t')
	    echo "$tab_separated_record"
	done | sort -nk1 >> outputs/der_records.tsv


	### ==================================
	### (4) Create "mapping_results.tsv"
	### ==================================

	         #1        #2            #3                  #4                 #5                   #6                           #7                          #8                 #9                 #10             #11           #12                   #13                   #14                 #15                           #16
	echo -e "Assembly\tSTAR_runtype\tOrganism_reference\tRef_estimated_len\tRef_FASTA_sequences\tRef_GFF3_unique_annotations\tRef_GFF3_total_annotations\tTotal_input_reads\tTotal_mapped_reads\tMapped_unique\tMulti_mapped\tMapped_too_many_loci\tTotal_unmapped_reads\tUnmapped_too_short\tUnmapped_too_many_mismatches\tUnmapped_other" > outputs/mapping_results.tsv

	for genome_id in "${!mapping_results[@]}"; do
		tab_separated_record=$(echo "${mapping_results[$genome_id]}" | tr ' ' '\t')
	    echo "$tab_separated_record"
	done | sort -nk1 >> outputs/mapping_results.tsv

	### ==================================
	### (5) Create "Assemblies.tsv"
	### ==================================

	### Calculate the frequencies of the reads based on the overrepresented sequences (PER assembly)
	# Notice:
	# - every awk command here is initiated with BEGIN {sum=0}, to ensure that awk retrieves a valid output
	#   even when at least one of the conditions is not met.
	# - every awk command has multiple conditions for designating and counting the reads based on the frequencies
	#   of each overrepresented sequence

	fastq_outputs_tsv="outputs/fastq_outputs.tsv"
	rep_records_tsv="outputs/rep_records.tsv"

	#        1      2             3             4                   5                6           7         8         9                        10               11          12               13              14                 15                   16           17                 18                19                20               21                  22                    23            24                  25                 26                 27                       28                      29          30         31                32                  33                  34                      
	echo -e "State\tOld_assembly\tNew_assembly\tOrganism_reference\tTaxID_reference\tBLAST_type\tHit_type\tDatabase\tClassification_attempts\tDerivative_seqs\tQuery_seqs\tClassified_seqs\tExplained_seqs\tIncorporated_seqs\tUnincorporated_seqs\tFailed_seqs\tUnclassified_seqs\tUnexplained_seqs\tClassified_reads\tExplained_reads\tIncorporated_reads\tUnincorporated_reads\tFailed_reads\tUnclassified_reads\tUnexplained_reads\tFailed_enrichment\tUnclassified_enrichment\tUnexplained_enrichment\tTotal_hits\tMean_hits\tGenome_expansion\tRetrieved_acc_seqs\tRequested_acc_seqs\tRepresented_overrep_seqs" > "outputs/Assemblies.tsv"

	for assembly_id in "${assemblies_list[@]}"; do

		if [[ -v assembly_stats["$assembly_id"] ]]; then

			# Column (19) Classified_reads 
			# --> Checks that Column 3 (Old_assembly) matches the iterable assembly and Column 11 (Hit accession) is defined (not equal to "-")
			classified_reads=$(awk -v assembly_id="$assembly_id" -F'\t' 'BEGIN {sum=0} NR>=2 && $3 == assembly_id && $11 != "-" {sum += $6} END {print sum}' "$rep_records_tsv")

			# Column (20) Explained_reads 
			# --> Checks that Column 3 (Old_assembly) matches the iterable assembly, Column 7 (Explained) is "TRUE" and Column 11 (Hit accession) is defined (not equal to "-")
			explained_reads=$(awk -v assembly_id="$assembly_id" -F'\t' 'BEGIN {sum=0} NR>=2 && $3 == assembly_id && $7 == "TRUE" && $11 != "-" {sum += $6} END {print sum}' "$rep_records_tsv")

			# Column (21) Incorporated_reads 
			# --> Checks that Column 3 (Old_assembly) matches the iterable assembly, Column 7 (Explained) is "TRUE", Column 8 (Incorporated) is "TRUE" and Column 11 (Hit accession) is defined (not equal to "-")
			incorp_reads=$(awk -v assembly_id="$assembly_id" -F'\t' 'BEGIN {sum=0} NR>=2 && $3 == assembly_id && $7 == "TRUE" && $8 == "TRUE" && $11 != "-" {sum += $6} END {print sum}' "$rep_records_tsv")

			# Column (22) Unincorporated_reads 
			# --> Checks that Column 3 (Old_assembly) matches the iterable assembly, Column 7 (Explained) is "TRUE", Column 8 (Incorporated) is "FALSE" and Column 11 (Hit accession) is defined (not equal to "-")
			unincorp_reads=$(awk -v assembly_id="$assembly_id" -F'\t' 'BEGIN {sum=0} NR>=2 && $3 == assembly_id && $7 == "TRUE" && $8 == "FALSE" && $11 != "-" {sum += $6} END {print sum}' "$rep_records_tsv")

			# Column (24) Unclassified_reads 
			# --> Checks that column 3 (Assembly) matches the iterable assembly and hit accession is undefined (equal to "-")
			unclassified_reads=$(awk -v assembly_id="$assembly_id" -F'\t' 'BEGIN {sum=0} NR>=2 && $3 == assembly_id && $11 == "-" {sum += $6} END {print sum}' "$rep_records_tsv")

			# Column (25) Unexplained_reads 
			# --> Checks that Column 3 (Old_assembly) matches the iterable assembly, Column 7 (Explained) is "FALSE" and Column 11 (Hit accession) is defined (not equal to "-")
			unexplained_reads=$(awk -v assembly_id="$assembly_id" -F'\t' 'BEGIN {sum=0} NR>=2 && $3 == assembly_id && $7 == "FALSE" && $11 != "-" {sum += $6} END {print sum}' "$rep_records_tsv")

			# Column (23) Failed_reads 
			failed_reads=$((unclassified_reads + unexplained_reads))

			# This awk function retrieves the total read count of unmapped reads (in Column 3), per assembly.
			# It's facilitated by looking for two substrings in the file names - "Unmapped" and "[assembly_id]"
			# If it fail to find a match, it will return 0, by default.
			unmapped_reads=$(awk -F'\t' -v assembly_id="$assembly_id" 'BEGIN {count=0} NR>=2 && index($2, "Unmapped") && index($2, assembly_id) {count = $3} END {print count}' "$fastq_outputs_tsv")

			if [[ "$unmapped_reads" -gt 0 ]]; then
				# Column (26) Failed_enrichment 
				failed_enrichment=$(awk -v failed_reads="$failed_reads" -v unmapped_reads="$unmapped_reads" 'BEGIN { printf "%.5f\n", failed_reads/unmapped_reads }')

				# Column (27) Unclassified_enrichment 
				unclassified_enrichment=$(awk -v unclassified_reads="$unclassified_reads" -v unmapped_reads="$unmapped_reads" 'BEGIN { printf "%.5f\n", unclassified_reads/unmapped_reads }')

				# Column (28) Unexplained_enrichment
				unexplained_enrichment=$(awk -v unexplained_reads="$unexplained_reads" -v unmapped_reads="$unmapped_reads" 'BEGIN { printf "%.5f\n", unexplained_reads/unmapped_reads }')
			else
				failed_enrichment=0
				unclassified_enrichment=0
				unexplained_enrichment=0
			fi

			IFS=' ' read -r -a asr <<< "${assembly_stats["$assembly_id"]}"
			#                               #1        #2        #3        #4        #5        #6        #7        #8        #9        #10       #11        #12        #13        #14        #15        #16        #17        #18        #19                 #20                #21             #22               #23             #24                   #25                  #26                  #27                        #28                       #29        #30        #31        #32        #33        #34     
			assembly_stats["$assembly_id"]="${asr[0]} ${asr[1]} ${asr[2]} ${asr[3]} ${asr[4]} ${asr[5]} ${asr[6]} ${asr[7]} ${asr[8]} ${asr[9]} ${asr[10]} ${asr[11]} ${asr[12]} ${asr[13]} ${asr[14]} ${asr[15]} ${asr[16]} ${asr[17]} ${classified_reads} ${explained_reads} ${incorp_reads} ${unincorp_reads} ${failed_reads} ${unclassified_reads} ${unexplained_reads} ${failed_enrichment} ${unclassified_enrichment} ${unexplained_enrichment} ${asr[28]} ${asr[29]} ${asr[30]} ${asr[31]} ${asr[32]} ${asr[33]}"
			tab_separated_record=$(echo "${assembly_stats["$assembly_id"]}" | tr ' ' '\t')
		    echo -e "$tab_separated_record" >> outputs/Assemblies.tsv
		fi

	done

	### ==================================
	### (6) Create "Assemblies_cumulative.tsv"
	### ==================================

	assemblies_cumulative_tsv="outputs/Assemblies_cumulative.tsv"

    #        #1     #2                  #3               #4          #5        #6        #7                       #8               #9          #10              #11             #12                #13                  #14          #15                #16               #17               #18              #19                 #20                   #21           #22                 #23                #24         #25
    echo -e "State\tOrganism_reference\tTaxID_reference\tBLAST_type\tHit_type\tDatabase\tClassification_attempts\tDerivative_seqs\tQuery_seqs\tClassified_seqs\tExplained_seqs\tIncorporated_seqs\tUnincorporated_seqs\tFailed_seqs\tUnclassified_seqs\tUnexplained_seqs\tClassified_reads\tExplained_reads\tIncorporated_reads\tUnincorporated_reads\tFailed_reads\tUnclassified_reads\tUnexplained_reads\tTotal_hits\tMean_hits" > "outputs/Assemblies_cumulative.tsv"

    for (( i = 0; i <= state; i++ )); do
    	for assembly_id in "${assemblies_list[@]}"; do
    		if [[ "$assembly_id" == *"S${i}"* ]]; then
    			IFS=' ' read -r -a as_r <<< "${assembly_stats["$assembly_id"]}"
    			break
    		fi
    	done

    	# cum_unmapped_reads=0

    	for assembly_id in "${assemblies_list[@]}"; do
    		if [[ "$assembly_id" == *"S${i}"* ]]; then

    			# if [[ -v mapping_results["$assembly_id"] ]]; then
    			# 	IFS=' ' read -r -a mapping_record <<< "${mapping_results["$assembly_id"]}"
				# 	unmapped_reads="${mapping_record[12]}"
				# 	cum_unmapped_reads=$((cum_unmapped_reads + unmapped_reads))
				# fi

    			IFS=' ' read -r -a asr <<< "${assembly_stats["$assembly_id"]}"

    			# Column (17) Classified_reads 
				cum_classified_reads_S["$i"]=$((cum_classified_reads_S["$i"] + asr[18]))

				# Column (18) Explained_reads 
				cum_explained_reads_S["$i"]=$((cum_explained_reads_S["$i"] + asr[19]))

				# Column (19) Incorporated_reads 
				cum_incorp_reads_S["$i"]=$((cum_incorp_reads_S["$i"] + asr[20]))

				# Column (20) Unincorporated_reads 
				cum_unincorp_reads_S["$i"]=$((cum_unincorp_reads_S["$i"] + asr[21]))

				# Column (21) Failed_reads 
				cum_failed_reads_S["$i"]=$((cum_failed_reads_S["$i"] + asr[22]))

				# Column (22) Unclassified_reads 
				cum_unclassified_reads_S["$i"]=$((cum_unclassified_reads_S["$i"] + asr[23]))

				# Column (23) Unexplained_reads 
				cum_unexplained_reads_S["$i"]=$((cum_unexplained_reads_S["$i"] + asr[24]))
			fi
		done

		# if [[ "$cum_unmapped_reads" -gt 0 ]]; then
		# 	# Column (24) Failed_enrichment 
		# 	failed_enrichment=$(( cum_failed_reads_S["$i"] / cum_unmapped_reads ))

		# 	# Column (25) Unclassified_enrichment 
		# 	unclassified_enrichment=$(( cum_unclassified_reads_S["$i"] / cum_unmapped_reads ))

		# 	# Column (26) Unexplained_enrichment
		# 	unexplained_enrichment=$(( cum_unexplained_reads_S["$i"] / cum_unmapped_reads ))
		# else
		# 	failed_enrichment=0
		# 	unclassified_enrichment=0
		# 	unexplained_enrichment=0
		# fi

    	#        #1    #2          #3          #4          #5          #6          #7          #8                              #9                         #10                                 #11                                #12                             #13                               #14                             #15                                   #16                                  #17                              #18                             #19                          #20                            #21                          #22                                #23                               #24                        #25          
    	echo -e "${i}\t${as_r[3]}\t${as_r[4]}\t${as_r[5]}\t${as_r[6]}\t${as_r[7]}\t${as_r[8]}\t${cum_derivative_seqs_S["$i"]}\t${cum_query_seqs_S["$i"]}\t${cum_classified_rep_seqs_S["$i"]}\t${cum_explained_rep_seqs_S["$i"]}\t${cum_incorp_rep_seqs_S["$i"]}\t${cum_unincorp_rep_seqs_S["$i"]}\t${cum_failed_rep_seqs_S["$i"]}\t${cum_unclassified_rep_seqs_S["$i"]}\t${cum_unexplained_rep_seqs_S["$i"]}\t${cum_classified_reads_S["$i"]}\t${cum_explained_reads_S["$i"]}\t${cum_incorp_reads_S["$i"]}\t${cum_unincorp_reads_S["$i"]}\t${cum_failed_reads_S["$i"]}\t${cum_unclassified_reads_S["$i"]}\t${cum_unexplained_reads_S["$i"]}\t${cum_total_hits_S["$i"]}\t${cum_mean_hits_S["$i"]}" >> "outputs/Assemblies_cumulative.tsv"
    
    	if [[ "$i" -eq "$state" ]]; then
    		break
    	fi

    done

	### ==================================
    ### (7) Create "assembly_stats_summary.tsv" 
	### ==================================	
	echo -e "Total_states\t$((state + 1))" > outputs/assembly_stats_summary.tsv
	echo -e "Last_state\tS${state}" >> outputs/assembly_stats_summary.tsv
	echo -e "Total_assemblies\t${#assemblies_list[@]}" >> outputs/assembly_stats_summary.tsv
	echo -e "Genome-based\t${genome_based_assemblies_count}" >> outputs/assembly_stats_summary.tsv
	echo -e "Protein-based\t${protein_based_assemblies_count}" >> outputs/assembly_stats_summary.tsv
	echo -e "Last_assembly\t${last_assemblyID}" >> outputs/assembly_stats_summary.tsv
	echo -e "Last_genome-based_assembly\t${last_genome_assemblyID}" >> outputs/assembly_stats_summary.tsv

	### ==================================
    ### (8) Create "accession_sequences_genome_expansion.tsv" 
	### ==================================	
    #        #1     #2        #3        #4                #5                  #6                  #7
    echo -e "Count\tAssembly\tHit_type\tGenome_expansion\tRetrieved_acc_seqs\tRequested_acc_seqs\tRepresented_overrep_seqs" > outputs/accession_sequences_genome_expansion.tsv

    i=0
    for assembly_id in "${assemblies_list[@]}"; do
    	((i++))
    	IFS=' ' read -r -a as_r <<< "${assembly_stats["$assembly_id"]}"
    	#        #1    #2              #3          #4           #5           #6           #7
    	echo -e "${i}\t${assembly_id}\t${as_r[6]}\t${as_r[30]}\t${as_r[31]}\t${as_r[32]}\t${as_r[33]}" >> outputs/accession_sequences_genome_expansion.tsv
    done

	### ==================================
    ### (9) Create "genome_outputs.tsv" 
	### ==================================	

	i=0
    if [[ "${#sample_genome_outputs[@]}" -gt 0 ]]; then
    	echo -e "Count\tGenome_output\tFASTA_sequences\tGFF3_unique_annotations\tGFF3_total_annotations\tAccession_gaps" > outputs/genome_outputs.tsv

	    for iterable_genome in "${sample_genome_outputs[@]}"; do
	    	IFS=' ' read -r -a sg_r <<< "${sample_genome_output_stats["$iterable_genome"]}"
	    	((i++))
	    	                                   #0          #1          #2          #3
	    	echo -e "${i}\t${iterable_genome}\t${sg_r[0]}\t${sg_r[1]}\t${sg_r[2]}\t${sg_r[3]}" >> outputs/genome_outputs.tsv
	    done
	fi

	### ======================================================================
	### Remove temporary files
    ### ======================================================================

    ### Assembly-based clean-up

    types_of_files_available_to_clean=("Input FASTQ" "Output FASTQ" "Input Genome" "Output BAM" "Input BLAST Query" "Output BLAST")

    echo "Clean-up >> Checking for temporary files to clean-up in the directory of sample '${sample_fastq}'..."
    echo "  This cleanup process will involve the removal of ${#cleanup_temp_files_types[@]}/${#types_of_files_available_to_clean[@]} types of files (according to user input):"
    for file_type in "${cleanup_temp_files_types[@]}"; do
    	echo "  * ${file_type}"
	done

    echo ""

    total_temp_files=()

    for assembly in "${assemblies_list[@]}"; do
    	echo "* Scanning files in Assembly #${assembly}..."

    	for file_type in "${types_of_files_available_to_clean[@]}"; do

    		file_type_match=false

    		# Check that the current iterable file type was designated for removal by the user
    		for i in "${!cleanup_temp_files_types[@]}"; do
    			designated_file_type="${cleanup_temp_files_types[$i]}"

    			if [[ "$designated_file_type" == "$file_type" ]]; then
    				file_type_match=true
    				break
    			fi
    		done

    		if [[ "$file_type_match" == true ]]; then

    			# Split the paths string of each file to individual paths (that will be globbed to match files)
    			IFS=' ' read -r -a cleanup_path_array <<< "${cleanup_temp_files_paths[$i]}"

    			temp_files=()

    			for cleanup_temp_path in "${cleanup_path_array[@]}"; do
    				cleanup_dir="${assembly}/${cleanup_temp_path%/*}"
    				cleanup_matches=("${assembly}/${cleanup_temp_path}"*)
    				temp_files+=("${cleanup_matches[@]}")
    				total_temp_files+=("${cleanup_matches[@]}")
    			done

    			full_cleanup_dir=$(realpath "$cleanup_dir")

	   			if [[ "$file_type" == "Input Genome" && "$import_primary_indexed_genome_dir" == "$full_cleanup_dir" ]]; then
	   				import_primary_indexed_genome_dir="[None]"
	   				echo ""
	    			echo " ## NOTICE! Multi-parameter conflict is imminent! ##"
	    			echo " "
	    			echo " * '-x' -> indexed origin genome is NOT set (--> it defaults to: 'S0_G0/Genome/')"
	    			echo " * '-T' -> temporary files 'Input Genome' flag is set to TRUE"
	    			echo ""
	    			echo " The clean-up process wants to remove the indexed genome files in '$cleanup_dir'," 
	    			echo " which are the very same files that CURATE has created before for the origin genome."
	    			echo " This could significantly prolong the processing of multiple samples, because it"
	    			echo " it will have to re-index them from scratch. In the future, we recommend indexing the" 
	    			echo " origin genome in a distinct directory, which is independent to all samples that you run."
	    			echo " For now, CURATE will RESET the Primary STAR indexing directory (S0_G0) to '[None].'"
	    			echo ""
	    		fi

    			if [[ "${#temp_files[@]}" -gt 0 ]]; then
    				echo "  * Cleaned up ${#temp_files[@]} ${file_type} file(s) from '$cleanup_dir'"		
    			fi
    		fi
    	done
    done

    if [[ "${#total_temp_files[@]}" -gt 0 ]]; then
		rm "${total_temp_files[@]}"
	    echo "* ${#total_temp_files[@]} total temporary file(s) have been cleaned up in the directory of sample '${sample_fastq}'!"
	else
		echo "* No temporary files were set for cleaning!"
	fi

    ### ======================================================================
    ### SUBSECTION 3.6: Print the log output:
    ### ======================================================================


    echo ""
    echo "---------------------------------------------------------------------"
    echo "================== Sample Processing is complete! ==================="
    echo "---------------------------------------------------------------------"
    echo ""
    echo "Sample #${sample_count} '${sample_fastq}' was successfully processed and analyzed."
    echo "Progress: ${sample_count}/${#fastq_inputs[@]} sample(s)"
    echo ""

    Job_Stopwatch "Sample - '${sample_fastq}'" "End"

    ### Create "job_metadata.tsv" - a full report of the job status
    error_count=$(grep -Ec "Error|ERROR|error " "$path_to_log_file")

    #          #1          #2        #3            #4                 #5            #6          #7     #8     #9    #10     #11    #12    #13    #14                   #15                   #16               #17    #18                                 #19                            #20                                  #21                         #22                                 #23                                     #24                                #25                                      #26                             #27                                     #28    #29    #30    #31    #32
    # echo -e "Start_time\tEnd_time\tDuration_run\tCumulative_errors\tInput_sample\tInput_type\tf_raw\tg_raw\tt_raw\to_raw\tx_raw\tX_raw\tH_raw\tH_threads_STAR_Index\tH_threads_STAR_Align\tH_RAM_STAR_Index\ts_raw\tPrimary_outFilterMismatchNoverLmax\tPrimary_outFilterMultimapNmax\tPrimary_outFilterMatchNminOverLread\tPrimary_outFilterMatchNmin\tPrimary_outFilterScoreMinOverLread\tConsecutive_outFilterMismatchNoverLmax\tConsecutive_outFilterMultimapNmax\tConsecutive_outFilterMatchNminOverLread\tConsecutive_outFilterMatchNmin\tConsecutive_outFilterScoreMinOverLread\tF_raw\tb_raw\tq_raw\tA_raw\td_raw" > outputs/job_metadata.tsv
    # echo -e "${start_time}\t${end_time}\t${duration}\t${error_count}\t${sample_fastq}\t${passed_parameters}" >> outputs/job_metadata.tsv

    job_metadata_tsv="outputs/job_metadata.tsv"

    echo -e "========= CURATE's Sample Job Metadata (job_metadata.tsv) =========" > "$job_metadata_tsv"
	echo -e "" >> "$job_metadata_tsv"
	echo -e "------- Sample Job Information -------" >> "$job_metadata_tsv"
	echo -e "Job_duration_longformat\t${duration}" >> "$job_metadata_tsv"
	echo -e "Job_duration_sec\t${elapsed_sec}" >> "$job_metadata_tsv"
	echo -e "Job_start\t${start_time}" >> "$job_metadata_tsv"
	echo -e "Job_end\t${end_time}" >> "$job_metadata_tsv"
	echo -e "Peak_RAM_KB\t-" >> "$job_metadata_tsv"
	echo -e "Peak_RAM_GB\t-" >> "$job_metadata_tsv"
	echo -e "Errors_count\t${error_count}" >> "$job_metadata_tsv"
	echo -e "" >> "$job_metadata_tsv"
	echo -e "------- Passed Job Parameters (User-input, defaults, and processes) -------" >> "$job_metadata_tsv"
	echo -e "ID\tDescription\tInput_parameter\tInput_value" >> "$job_metadata_tsv"
	echo -e "0\tInput_type\tNone\t${passed_parameters[0]}" >> "$job_metadata_tsv"
	echo -e "" >> "$job_metadata_tsv"
	echo -e "****** Required parameters ******" >> "$job_metadata_tsv"
	echo -e "1\tSample\ti\t${sample_fastq}" >> "$job_metadata_tsv"
	echo -e "2\tGenome_FASTA\tf\t${passed_parameters[1]}" >> "$job_metadata_tsv"
	echo -e "3\tGenome_GFF3\tg\t${passed_parameters[2]}" >> "$job_metadata_tsv"
	echo -e "4\tOutput_dir\to\t${passed_parameters[3]}" >> "$job_metadata_tsv"
	echo -e "" >> "$job_metadata_tsv"
	echo -e "****** Optional parameters (Defaults) ******" >> "$job_metadata_tsv"
	echo -e "5\tImported_main_ref_index_dir\tx\t${passed_parameters[4]}" >> "$job_metadata_tsv"
	echo -e "6\tExported_main_ref_index_dir\tX\t${passed_parameters[5]}" >> "$job_metadata_tsv"
	echo -e "7\tAllocated_STAR_resources\tH\t${passed_parameters[6]}" >> "$job_metadata_tsv"
	echo -e "7A\tSTAR_Index_threads\t\t${passed_parameters[7]}" >> "$job_metadata_tsv"
	echo -e "7B\tSTAR_Align_threads\t\t${passed_parameters[8]}" >> "$job_metadata_tsv"
	echo -e "7C\tSTAR_Index_max_RAM_GB\t\t${passed_parameters[9]}" >> "$job_metadata_tsv"
	echo -e "8\tSTAR_Align_parameters\ts\t${passed_parameters[10]}" >> "$job_metadata_tsv"
	echo -e "" >> "$job_metadata_tsv"
	echo -e ">>> Primary STAR Run (Parameter 8, 's') <<<" >> "$job_metadata_tsv"
	echo -e "8A.1\toutFilterMismatchNoverLmax\t\t${passed_parameters[11]}" >> "$job_metadata_tsv"
	echo -e "8A.2\toutFilterMultimapNmax\t\t${passed_parameters[12]}" >> "$job_metadata_tsv"
	echo -e "8A.3\toutFilterMatchNminOverLread\t\t${passed_parameters[13]}" >> "$job_metadata_tsv"
	echo -e "8A.4\toutFilterMatchNmin\t\t${passed_parameters[14]}" >> "$job_metadata_tsv"
	echo -e "8A.5\toutFilterScoreMinOverLread\t\t${passed_parameters[15]}" >> "$job_metadata_tsv"
	echo -e ">>> Consecutive STAR Runs (Parameter 8, 's') <<<" >> "$job_metadata_tsv"
	echo -e "8B.1\toutFilterMismatchNoverLmax\t\t${passed_parameters[16]}" >> "$job_metadata_tsv"
	echo -e "8B.2\toutFilterMultimapNmax\t\t${passed_parameters[17]}" >> "$job_metadata_tsv"
	echo -e "8B.3\toutFilterMatchNminOverLread\t\t${passed_parameters[18]}" >> "$job_metadata_tsv"
	echo -e "8B.4\toutFilterMatchNmin\t\t${passed_parameters[19]}" >> "$job_metadata_tsv"
	echo -e "8B.5\toutFilterScoreMinOverLread\t\t${passed_parameters[20]}" >> "$job_metadata_tsv"
	echo -e "" >> "$job_metadata_tsv"
	echo -e "9\tTypes_of_temp_files_to_cleanup\tT\t${passed_parameters[21]}" >> "$job_metadata_tsv"
	echo -e "10\tOutput_file_flags\tO\t${passed_parameters[22]}" >> "$job_metadata_tsv"
	echo -e "11\tPreprocessing_procedure\tp\t${passed_parameters[23]}" >> "$job_metadata_tsv"
	echo -e "12\tPreprocessing_temp_file_flags\tP\t${passed_parameters[24]}" >> "$job_metadata_tsv"
	echo -e "13\tFinal_state\tF\t${passed_parameters[25]}" >> "$job_metadata_tsv"
	echo -e "14\tBLAST_commands_per_State\tb\t${passed_parameters[26]}" >> "$job_metadata_tsv"
	echo -e "" >> "$job_metadata_tsv"

	for b_i in $(printf '%s\n' "${!blast_commands_dict[@]}" | sort -n); do
	    echo -e ">>> BLAST Instructions for State #${b_i} <<<" >> "$job_metadata_tsv"
	    echo -e "14.${b_i}.a\tCommand\t\t${blast_commands_dict[$b_i]}" >> "$job_metadata_tsv"
	    echo -e "14.${b_i}.b\tOrganism_ref\t\t${state_organism_references[$b_i]}" >> "$job_metadata_tsv"
	    echo -e "14.${b_i}.c\tOrganism_ref_underscore\t\t${state_organism_references_underscore[$b_i]}" >> "$job_metadata_tsv"
	    echo -e "14.${b_i}.d\tOrganism_ref_TaxID\t\t${state_taxid_references[$b_i]}" >> "$job_metadata_tsv"
	done
	
	echo -e "" >> "$job_metadata_tsv"
	echo -e "15\tQuery_batch_sizes_per_State\tq\t${passed_parameters[27]}" >> "$job_metadata_tsv"
	echo -e "16\tAttempt_filters_per_State\tA\t${passed_parameters[28]}" >> "$job_metadata_tsv"
	echo -e "17\tDerivatives_overlap_in_last_State\td\t${passed_parameters[29]}" >> "$job_metadata_tsv"
	echo -e "------- End of job metadata parameters -------" >> "$job_metadata_tsv"

	### ==================================
    ### (10) Create "sample_report.tsv" 
	### ==================================

	sro="outputs/sample_report.tsv"

	echo -e "========= CURATE's FASTQ Sample Report (sample_report.tsv) =========" > "$sro"
	echo -e "" >> "$sro"
	echo -e "------- General -------" >> "$sro"
	echo -e "Sample\t${sample_fastq}" >> "$sro"
	echo -e "Job_duration_longformat\t${duration}" >> "$sro"
	echo -e "Job_duration_sec\t${elapsed_sec}" >> "$sro"
	echo -e "Job_start\t${start_time}" >> "$sro"
	echo -e "Job_end\t${end_time}" >> "$sro"
	echo -e "Total_reads_count\t${sample_original_total_fastq_reads}" >> "$sro"

	echo -e "" >> "$sro"
	echo -e "##### READS ANALYSIS #####" >> "$sro"
	echo -e "" >> "$sro"
	echo -e "------- Primary & Consecutive STAR Align Results (mapping_results.tsv) -------" >> "$sro"
	echo -e "" >> "$sro"

	cat outputs/mapping_results.tsv >> "$sro"

	echo -e "" >> "$sro"
	echo -e "------- Preprocessing of 'Unmapped.out.mate1' [Primary STAR, S0_G0] (Preprocessing.tsv) -------" >> "$sro"
	echo -e "Total_utilities\t${#utility_list[@]}" >> "$sro"
	echo -e "" >> "$sro"
    if [[ "${#utility_list[@]}" -gt 0 ]]; then
    	cat outputs/Preprocessing.tsv >> "$sro"

    	if [[ -f "outputs/Preprocessing_AdapTrim.tsv" ]]; then
    		echo -e "" >> "$sro"
    		cat outputs/Preprocessing_AdapTrim.tsv >> "$sro"
    	fi

	else
		echo -e "* This sample was not preprocessed at all!" >> "$sro"
	fi
	
	echo -e "" >> "$sro"
	echo -e "------- FASTQ Outputs Processing (fastq_outputs.tsv) -------" >> "$sro"
	echo -e "Total_FASTQ_outputs\t${#fastq_outputs[@]}" >> "$sro"
	echo -e "" >> "$sro"
    i=0
    if [[ "${#fastq_outputs[@]}" -gt 0 ]]; then
    	cat outputs/fastq_outputs.tsv >> "$sro"
	else
		echo -e "* There are no FASTQ outputs for this sample!" >> "$sro"
    fi

    echo -e "" >> "$sro"
    echo -e "##### OVERREPRESENTED SEQUENCES & READS CLASSIFICATION #####" >> "$sro"
    echo -e "" >> "$sro"
	echo -e "------- Classification & Hits [per Assembly] (Assemblies.tsv) -------" >> "$sro"
	echo -e "" >> "$sro"
	cat outputs/Assemblies.tsv >> "$sro"
	echo -e "" >> "$sro"
	echo -e "------- Cumulative Classification & Hits [per State] (Assemblies_cumulative.tsv) -------" >> "$sro"
	echo -e "" >> "$sro"
	cat outputs/Assemblies_cumulative.tsv >> "$sro"
    echo -e "" >> "$sro"
    echo -e "##### ASSEMBLY STATS, ACCESSION SEQUENCES & GENOME EXPANSION #####" >> "$sro"
	echo -e "" >> "$sro"

	echo -e "------- Assembly Stats Summary (assembly_stats_summary.tsv) -------" >> "$sro"
	echo -e "" >> "$sro"
	cat outputs/assembly_stats_summary.tsv >> "$sro"

    echo -e "" >> "$sro"
    echo -e "------- Accession Sequences & Genome Expansion (accession_sequences_genome_expansion.tsv) -------" >> "$sro"
    echo -e "" >> "$sro"
    cat outputs/accession_sequences_genome_expansion.tsv >> "$sro"

    echo -e "" >> "$sro"
    echo -e "------- Genome Outputs Processing (genome_outputs.tsv) -------" >> "$sro"
    echo -e "Total_genome_outputs\t${#sample_genome_outputs[@]}" >> "$sro"
    echo -e "Total_genome_output_files\t$(( ${#sample_genome_outputs[@]} * 2 ))" >> "$sro"
    echo -e "" >> "$sro"

    i=0
    if [[ "${#sample_genome_outputs[@]}" -gt 0 ]]; then
    	cat outputs/genome_outputs.tsv >> "$sro"
	else
		echo -e "* There are no genome outputs for this sample!" >> "$sro"
	fi

    echo ""
    echo "##### READS ANALYSIS #####"
    echo ""
    echo "------- STAR Align Results (mapping_results.tsv) -------"

    if [[ "${#assemblies_list[@]}" -gt 0 ]]; then

	    # Iterate over all assemblies
	    for assembly in "${assemblies_list[@]}"; do

	    	# Check that the assembly is a valid-genome that underwent STAR
	    	if [[ -v mapping_results["$assembly"] ]]; then
	    		IFS=' ' read -r -a mapping_results_per_genome <<< "${mapping_results["$assembly"]}"

		        if [[ "$assembly" == "S0_G0" ]]; then
		        	echo "## Genome #${assembly} (Origin, Primary STAR run):"
		        else
		        	echo "## Genome #${assembly} (Subset, Consecutive STAR run):"
		        fi

		        echo " Reference stats:"
		        echo "   Organism:                      ${mapping_results_per_genome[2]}"
		        echo "   Estimated length [bp]:         ${mapping_results_per_genome[3]}"
		        echo "   FASTA sequences:               ${mapping_results_per_genome[4]}"
		        echo "   GFF3 unique annotations:       ${mapping_results_per_genome[5]}"
		        echo "   GFF3 total annotations:        ${mapping_results_per_genome[6]}"
		        echo ""
		        echo " Input reads:                     ${mapping_results_per_genome[7]}"
		        echo " Total mapped reads:              ${mapping_results_per_genome[8]}"
		        echo "   Mapped unique:                 ${mapping_results_per_genome[9]}"
		        echo "   Multi mapped:                  ${mapping_results_per_genome[10]}"
		        echo "   Mapped too many loci:          ${mapping_results_per_genome[11]}"
		        echo " Total unmapped reads:            ${mapping_results_per_genome[12]}"
		        echo "   Unmapped too short:            ${mapping_results_per_genome[13]}"
		        echo "   Unmapped too many mismatches:  ${mapping_results_per_genome[14]}"
		        echo "   Unmapped other:                ${mapping_results_per_genome[15]}"
		        echo ""
		    fi
	    done
	else
		echo "* This sample didn't undergo STAR Align at all!"
	fi

	echo ""
    echo "------- Preprocessing of 'Unmapped.out.mate1' [Primary STAR, S0_G0] (Preprocessing.tsv) -------"
    echo "Total utilities: ${#utility_list[@]} preprocessing steps (utilities)"
    echo ""

    if [[ "${#preprocess_stats[@]}" -gt 0 ]]; then
    	action_count=0
	    for action_key in "${utility_list[@]}"; do
            action_count=$((action_count + 1))
            
            IFS=' ' read -r -a action_val_list <<< "${preprocess_stats["$action_key"]}"
            echo "(${action_count}) ${action_key}:"
	    	echo "  ## Filter: ${preprocess_filters["$action_key"]}"
	    	echo ""
            echo "  Before (Input)     = ${action_val_list[0]}"
            echo "  After (Surviving)  = ${action_val_list[1]} ($((action_val_list[1] * 100 / action_val_list[0]))%)  -->  Unmapped_${action_key}.out.mate1" 
            echo "  Filtered (Dropped) = ${action_val_list[2]} ($((action_val_list[2] * 100 / action_val_list[0]))%)"
	    	echo ""
	    done

	else
		echo "* This sample was not preprocessed at all!"
	fi
	
    echo ""
    echo "------- FASTQ Outputs Processing -------"
    echo "'${sample_fastq}' (Origin sample) contains ${sample_original_total_fastq_reads} reads."
    echo ""
    i=0
    if [[ "${#fastq_outputs[@]}" -gt 0 ]]; then
	    echo "FASTQ output files: ${#fastq_outputs[@]}"
	    echo ""
	    for fastq in "${fastq_outputs[@]}"; do
	    	((i++))
	    	echo "### [$i] ${fastq} ###" 
			echo " * ${fqQ_total_counts["$fastq"]} total reads"
			echo "   * ${fqQ_per_freq_read_len["$fastq"]}% (${fqO_counts_freq_read_len["$fastq"]}/${fqQ_total_counts["$fastq"]}) at ${fqO_freq_read_len["$fastq"]} bp."
			echo "   * Search pattern: ${fastq_search_patterns[$fastq]}"
			echo ""
		done
	else
		echo "* There are no FASTQ outputs for this sample!"
		echo ""
    fi

    echo "##### OVERREPRESENTED SEQUENCES & READS CLASSIFICATION #####"
    echo ""

    # BLAST Job Details
    echo "------- BLAST Job Details (Assemblies.tsv & Assemblies_cumulative.tsv) -------"
    for (( i = 0; i <= state; i++ )); do
    	for assembly in "${assemblies_list[@]}"; do
    		if [[ "$assembly" == *"S${i}"* ]]; then
    			IFS=' ' read -r -a as_r <<< "${assembly_stats[$assembly]}"
    			break
    		fi
    	done

    	echo "### State #${i} - ${as_r[5]} Submission ###"
    	echo "Organism reference:       ${as_r[3]} (${as_r[4]})"
    	echo "BLAST type:               ${as_r[5]}"
    	echo "Hit type:                 ${as_r[6]}"
    	echo "Database:                 ${as_r[7]}"
    	echo "Classification attempts:  ${as_r[8]}"
    	echo ""
    done

    # Classification Overview [per Assembly]:
    echo "------- Classification & Hits [per Assembly] (Assemblies.tsv) -------"
    for assembly_id in "${assemblies_list[@]}"; do
    	if [[ -v assembly_stats["$assembly_id"] ]]; then

    		IFS=' ' read -r -a asr <<< "${assembly_stats["$assembly_id"]}"

    		echo "### Assembly #${assembly_id} ###"
	    	echo " Derivative sequences:            ${asr[9]}"
	    	echo " Query sequences:                 ${asr[10]}"
	    	echo "   Classified sequences:          ${asr[11]} (${asr[18]} reads)"
	    	echo "     Explained sequences:         ${asr[12]} (${asr[19]} reads)"
	    	echo "       Incorporated sequences:    ${asr[13]} (${asr[20]} reads)"
	    	echo "       Unincorporated sequences:  ${asr[14]} (${asr[21]} reads)"
	    	echo ""
	    	echo "   FAILED sequences:              ${asr[15]} (${asr[22]} reads)"
	    	echo "     Unclassified sequences:      ${asr[16]} (${asr[23]} reads)"
	    	echo "     Unexplained sequences:       ${asr[17]} (${asr[24]} reads)"	    	
	    	echo ""
	    	echo " Enrichment ratios:"
	    	echo "   Failed:                        ${asr[25]}"
	    	echo "   Unclassified:                  ${asr[26]}"
	    	echo "   Unexplained:                   ${asr[27]}"
	    	echo ""
	    	echo " Total hits:                      ${asr[28]}"
	    	echo " Mean hits:                       ${asr[29]}"
	    	echo ""
		else
			echo "* No statistics have been gathered from Assembly #${i}!"
			echo ""
		fi
	done

    # Cumulative Classification Overview [per State]:
    echo "------- Cumulative Classification & Hits [per State] (Assemblies_cumulative.tsv) -------"
	for (( i = 0; i <= state; i++ )); do
		if [[ -v cum_query_seqs_S["$i"] ]]; then
	    	echo "### State #${i} ###"
	    	echo " Derivative sequences:            ${cum_derivative_seqs_S["$i"]}"
	    	echo " Query sequences:                 ${cum_query_seqs_S["$i"]}"
	    	echo "   Classified sequences:          ${cum_classified_rep_seqs_S["$i"]} (${cum_classified_reads_S["$i"]} reads)"
	    	echo "     Explained sequences:         ${cum_explained_rep_seqs_S["$i"]} (${cum_explained_reads_S["$i"]} reads)"
	    	echo "       Incorporated sequences:    ${cum_incorp_rep_seqs_S["$i"]} (${cum_incorp_reads_S["$i"]} reads)"
	    	echo "       Unincorporated sequences:  ${cum_unincorp_rep_seqs_S["$i"]} (${cum_unincorp_reads_S["$i"]} reads)"
	    	echo ""
	    	echo "   FAILED sequences:              ${cum_failed_rep_seqs_S["$i"]} (${cum_failed_reads_S["$i"]} reads)"
	    	echo "     Unclassified sequences:      ${cum_unclassified_rep_seqs_S["$i"]} (${cum_unclassified_reads_S["$i"]} reads)"
	    	echo "     Unexplained sequences:       ${cum_unexplained_rep_seqs_S["$i"]} (${cum_unexplained_reads_S["$i"]} reads)"	    	
	    	echo ""
	    	echo " Total hits:                      ${cum_total_hits_S["$i"]}"
	    	echo " Mean hits:                       ${cum_mean_hits_S["$i"]}"
	    	echo ""
		else
			echo "* No statistics have been gathered from State #${i}!"
			echo ""
		fi
	done

	echo "Key:"
	echo " Derivative sequences = Short sequences contained by representatives (not queued as queries)"
	echo " Query sequences = All representatives that were submitted to BLAST as queries, containing:"
	echo "   Classified sequences = Sequences that received at least one hit, containing:"
	echo "     Explained sequences = PASSED & classified sequences, containing:"
	echo "       Incorporated sequences = Sequences that are contained by contigs that form a genome"
	echo "       Unincorporated sequences = Sequences that are not contained by contigs"
	echo ""
	echo "   FAILED sequences, containing:"
	echo "     Unclassified sequences = Sequences that FAILED to receive hits"
	echo "     Unexplained sequences = Sequences that FAILED to pass thresholds"
	echo ""
	echo " Total hits = Total number of BLAST accessions that match to a classified overrepresented sequence"
	echo " Mean hits = Mean number of BLAST accessions per classified overrepresented sequence"

    echo ""
    echo "##### ASSEMBLY STATS, ACCESSION SEQUENCES & GENOME EXPANSION #####"
	echo ""

	echo "------- Assembly Stats Summary (assembly_stats_summary.tsv) -------"
	echo "Total states:                $((state + 1))"
	echo "Last state:                  State #${state}"
	echo "Total assemblies:            ${#assemblies_list[@]}"
	echo "  Genome-based:              ${genome_based_assemblies_count}"
	echo "  Protein-based:             ${protein_based_assemblies_count}"
	echo "Last assembly:               ${last_assemblyID}"
	echo "Last genome-based assembly:  ${last_genome_assemblyID}"
	echo ""
	echo "Assemblies in order:"
	for i in "${!assemblies_list[@]}"; do
		echo "($((i + 1))) ${assemblies_list[$i]}"
	done

	echo ""
	echo "------- Accession Sequences & Genome Expansion (accession_sequences_genome_expansion.tsv) -------"
	for assembly_id in "${assemblies_list[@]}"; do
    	IFS=' ' read -r -a as_r <<< "${assembly_stats["$assembly_id"]}"
    	echo ""
    	echo "### Assembly #${assembly_id} ###"
    	echo "Hit Type:                                    ${as_r[6]}"
    	echo "Genome Expansion:                            ${as_r[30]}"
    	echo "Accession sequences (retrieved/requested):   ${as_r[31]}/${as_r[32]}"
    	echo "Represented overrepresented sequences:       ${as_r[33]}"
	done

	echo ""
	echo "------- Genome Outputs Processing (genome_outputs.tsv) -------"

	i=0
	if [[ "${#sample_genome_outputs[@]}" -gt 0 ]]; then
		echo "Total genome outputs: ${#sample_genome_outputs[@]}"
		echo "Total genome output files: $(( ${#sample_genome_outputs[@]} * 2 ))"

		for iterable_genome in "${sample_genome_outputs[@]}"; do
	    	
	    	IFS=' ' read -r -a sg_r <<< "${sample_genome_output_stats["$iterable_genome"]}"
	    	((i++))

	    	echo ""
	    	echo "### [$i] ${iterable_genome} ###" 
	    	if [[ "${sg_r[3]}" -eq 0 ]]; then
	    		echo " * Passed! No gaps - all FASTA accessions contain all GFF3 accessions as expected."
	    	else
	    		echo " * Failed! GFF3 has introduced an unexpected gap of ${sg_r[3]} accessions."
	    		echo "   Please investigate this manually."
	    	fi

	    	echo ""
	    	echo "  FASTA: ${sg_r[0]} accessions (sequences)"
	    	echo "  GFF3:  ${sg_r[1]} unique accessions (annotations)"
	    	echo "         ${sg_r[2]} total accessions (annotations)"
	    	echo ""
	    	echo "  File outputs:"
	    	echo "    ${iterable_genome}.fasta"
	    	echo "    ${iterable_genome}.gff3"
		done
	else
		echo "* There are no genome outputs for this sample!"
		echo ""
	fi

	echo "===================================================================="

	LOCK_SampleProcessing=true

}

Consensus_Processing() {

	## Validate input and output directories
	consensus_input_dir="$(realpath "$1")"
	consensus_output_dir="$(realpath "$2")"

	## Validate "hit_categories" variable
	issues_to_address=0
	IFS=',' read -ra hit_category <<< "$hit_categories"

	for category_and_regex in "${hit_category[@]}"; do

	    # Trim leading/trailing whitespace if any exists
	    category_and_regex=$(echo "$category_and_regex" | xargs)
	    
	    # 1. Check for the mandatory '=' character separating category and rules
	    if [[ ! "$category_and_regex" =~ = ]]; then
	    	((issues_to_address++))
	        echo "Error >> CURATE found a missing '=' in the following category block: '$category_and_regex'"
	        echo "         Please define the category and its classification rules by using this format: 'Category=[keyword1|keyword2...]'"
	    fi

	    # Split the term "[category]=[regex rules]" to right and left parts
	    category="${category_and_regex%%=*}"
	    regex_rules="${category_and_regex#*=}"

	    # If a category name string is empty
	    if [[ -z "$category" ]]; then
	    	((issues_to_address++))
	        echo "Error >> CURATE found a misconfigured category name before '=' in the element: '=$regex_rules'. Please fix this and then try again."
	    fi

	    # If a the regex rules string is empty
	    if [[ -z "$regex_rules" ]]; then
	    	((issues_to_address++))
	        echo "Error >> CURATE found that '$category' does not have any regex keywords defined after the '=' symbol! Please define them and then try again."
	    fi
	done

	### STOP-SIGN CHECKPOINT ###
	if [[ "$issues_to_address" -gt 0 ]]; then
		echo "*** Heads up! Please address ${issues_to_address} issue(s) involving one or more parameters (as mentioned above ^^) before proceeding."
		# exit 1
	fi

	shopt -s nullglob

	time_date=$(date "+%H_%M-%d_%m_%Y")
	path_to_log_file="$consensus_output_dir/final_$final_${time_date}.out"
	exec > >(tee -a "$path_to_log_file") 2>&1

	echo ""
	echo ">>>>> Starting CURATE - Consensus Processing <<<<<"
    echo ""
    echo "======================= Running Consensus Processing ======================="
    echo "Input directory:    '${consensus_input_dir}'"
    echo "Output directory:   '${consensus_output_dir}'"
    echo "============================================================================"
    echo ""

	echo "* Scanning samples in '$consensus_input_dir'..."

	## Validate the input directory and its subdirectories

	# Ensure that the input directory contains at least one sample subdirectory

	dir_list=("$consensus_input_dir"/*/)
	samples_dir_list=()
	sample_list=()

	for i in "${!dir_list[@]}"; do
		if [[ "$(basename "${dir_list[$i]}")" == "logs" ]]; then
			unset "dir_list[$i]"
			dir_list=("${dir_list[@]}") # Re-index the indices to make them consequential (0, 1, 2), without any holes
		fi
	done

	if [[ "${#dir_list[@]}" -eq 0 ]]; then
		echo "* No sample directories were found inside the input directory: '$consensus_input_dir'"
		echo "  Consensus Processing requires passing an input directory that contains at least 1 sample directory."
		exit 1
	fi

	incomplete_sample_dirs=0

	# Ensure that each sample subdirectory contains all of the required TSV files

	for sample_dir in "${dir_list[@]}"; do

		sample=$(basename "$sample_dir")

		echo ">> Looking up at '$sample'... (Path: $sample_dir)"

		# Link variables to the TSV files for quick access:
		sample_report_tsv="$sample_dir/outputs/sample_report.tsv"
		rep_records_tsv="$sample_dir/outputs/rep_records.tsv"
		mapping_results_tsv="$sample_dir/outputs/mapping_results.tsv"
		preprocessing_tsv="$sample_dir/outputs/Preprocessing.tsv"
		fastq_outputs_tsv="$sample_dir/outputs/fastq_outputs.tsv"
		assemblies_tsv="$sample_dir/outputs/Assemblies.tsv"
		assemblies_cumulative_tsv="$sample_dir/outputs/Assemblies_cumulative.tsv"
		assembly_stats_summary_tsv="$sample_dir/outputs/assembly_stats_summary.tsv"
		acc_seq_genome_expansion_tsv="$sample_dir/outputs/accession_sequences_genome_expansion.tsv"
		genome_outputs_tsv="$sample_dir/outputs/genome_outputs.tsv"
		job_metadata_tsv="$sample_dir/outputs/job_metadata.tsv"

		files_found=()
		files_to_check=(
			"$sample_report_tsv"
			"$rep_records_tsv"
			"$mapping_results_tsv"
			"$preprocessing_tsv"
			"$fastq_outputs_tsv"
			"$assemblies_tsv"
			"$assemblies_cumulative_tsv"
			"$assembly_stats_summary_tsv"
			"$acc_seq_genome_expansion_tsv"
			# "$genome_outputs_tsv"
			"$job_metadata_tsv"
			# "[Organism]_S#_Contigs.fasta"
			# "[Organism]_S#_Contigs.gff3"
		)

		for file in "${files_to_check[@]}"; do
			if [[ "$file" != "[Organism]_S#_Contigs.fasta" && "$file" != "[Organism]_S#_Contigs.gff3" ]]; then
				if [[ -f "$file" ]]; then
					files_found+=("$file")
				else
					echo "Warning >> Sample $(basename "$sample_dir") tried locating '$file' but it doesn't exist! It's required for the Consensus Processing."
				fi
			fi
		done

		genome_fasta_list=("$sample_dir/outputs/"*"_Contigs.fasta")
		genome_gff3_list=("$sample_dir/outputs/"*"_Contigs.gff3")

		if [[ "${#genome_fasta_list[@]}" -eq 0 || "${#genome_gff3_list[@]}" -eq 0 ]]; then
			echo "   * NOTICE: CURATE tried locating any Contigs-based genomes in '$(basename "$sample_dir")', but they are missing."
			echo "     Here's what's missing:"
			
			if [[ "${#genome_fasta_list[@]}" -eq 0 ]]; then
				echo "     - At least one FASTA genome file."
			fi

			if [[ "${#genome_gff3_list[@]}" -eq 0 ]]; then
				echo "     - At least one GFF3 genome file."
			fi

			echo " ^^ While not mandatory, CURATE will skip this sample in the Consensus Genome assembly."
			# echo "         - [Organism]_S#_Contigs.fasta"
			# echo "         - [Organism]_S#_Contigs.gff3"
		fi

		if [[ "${#files_to_check[@]}" -eq "${#files_found[@]}" ]]; then
			samples_dir_list+=("$sample_dir")
			sample_list+=("$sample")
			echo "* Verified the sample contents of '$sample'"
		else
			((incomplete_sample_dirs++))
		fi

	done

	# The number of verified samples should match the number of indexed sample directories
	if [[ "${#samples_dir_list[@]}" -ne "${#dir_list[@]}" ]]; then
		echo ""
		echo "WARNING >>"
		echo "  After looking up ${#dir_list[@]} sample directories in '$consensus_input_dir',"
		echo "  CURATE's Consensus Processing will skip ${incomplete_sample_dirs} sample(s) (out of ${#dir_list[@]}), because they have some missing items."
		echo "  Please make sure that each sample directory lists the following files:"
		echo ""
		echo "  MUST have TSV files:"
		echo "  - sample_report.tsv"
		echo "  - rep_records.tsv"
		echo "  - mapping_results.tsv"
		echo "  - Preprocessing.tsv"
		echo "  - fastq_outputs.tsv"
		echo "  - Assemblies.tsv"
		echo "  - Assemblies_cumulative.tsv"
		echo "  - assembly_stats_summary.tsv"
		echo "  - accession_sequences_genome_expansion.tsv"
		echo "  - job_metadata.tsv"
		echo ""
		echo "  RECOMMENDED Contigs-based Genomes (at least three of the following files):"
		echo "  - [Organism]_S#_Contigs.fasta"
		echo "  - [Organism]_S#_Contigs.gff3"
		echo "  - genome_outputs.tsv"
	fi

	if [[ "${#samples_dir_list[@]}" -gt 0 ]]; then
		echo ""
		echo ">> Detected ${#samples_dir_list[@]} valid sample(s) (out of ${#dir_list[@]} sample(s)) in '$consensus_input_dir'"
		echo ""
	else
		echo ""
		echo "Error >> No valid samples were found (out of ${#dir_list[@]} sample(s)) in '$consensus_input_dir'"
		echo "         Therefore, CURATE's Consensus Processing run will be aborted. Please make sure they all contain the forementioned files (^^)."
		echo ""
		exit 1
	fi

	Job_Stopwatch "Job" "Start"

	### Create "Consensus_S#_Contigs.fasta" & "Consensus_S#_Contigs.gff3":

	consensus_last_genome_state=0

	for sample_dir in "${samples_dir_list[@]}"; do

		assembly_stats_summary_tsv="$sample_dir/outputs/assembly_stats_summary.tsv"

		# (23) Last_genome-based_assembly
		last_genome_assemblyID=$(awk -F'\t' 'NR==7 {print $2}' "$assembly_stats_summary_tsv")

		last_genome_state="${last_genome_assemblyID#S}"    # Removes "S" from the front -> "0_G1"
		last_genome_state="${last_genome_state%%_*}" # Removes everything after "_" -> "0"

		if [[ "$last_genome_state" -gt "$consensus_last_genome_state" ]]; then
			consensus_last_genome_state="$last_genome_state"
		fi
	done

	echo "* Highest last genome-based state is State #${consensus_last_genome_state}, and CURATE will expect $((consensus_last_genome_state + 1)) genome(s) at most."

	organism_refs_array=()
	unset consensus_state_to_ref
	declare -g -A consensus_state_to_ref
	pass_consensus_genome=true

	for sample_dir in "${samples_dir_list[@]}"; do

		assembly_stats_summary_tsv="$sample_dir/outputs/assembly_stats_summary.tsv"
		assemblies_cumulative_tsv="$sample_dir/outputs/Assemblies_cumulative.tsv"

		mapfile -t organism_refs_array < <(awk 'NR >= 2 && index($5, "Nucleotide") { print $2 }' "$assemblies_cumulative_tsv")	

		if [[ "${#organism_refs_array[@]}" -le "$((consensus_last_genome_state + 1))" ]]; then

			for i in "${!organism_refs_array[@]}"; do
				if [[ ! -v consensus_state_to_ref["$i"] ]]; then
					consensus_state_to_ref["$i"]="${organism_refs_array[$i]}"
				elif [[ "${organism_refs_array[$i]}" != "${consensus_state_to_ref[$i]}" ]]; then
					pass_consensus_genome=false
					echo "Error >> CURATE has detected that State #${i} in sample '$(basename "$sample_dir")' uses '${organism_refs_array[$i]}' as reference."
					echo "         This reference is inconsistent with the expected consesus reference - '${consensus_state_to_ref[$i]}."
					echo "         Please check this sample, and then try running CURATE again."
				fi
			done

		else
			pass_consensus_genome=false
			echo "Error >> CURATE has found that sample '$(basename "$sample_dir")' has ${#organism_refs_array[@]} genome-based states."
			echo "         It is unexpectedly higher than the $((consensus_last_genome_state + 1)) known consenus genome-states."
			echo "         Please check this sample, and then try running CURATE again."
		fi
	done

	if [[ "$pass_consensus_genome" == false ]]; then
		exit 1
	fi

	tab_separated_sample_list=$(IFS=$'\t'; echo "${sample_list[*]}")

	### Consensus_accessions.tsv:
	echo -e "Record_ID\tAccession\tAcc_length\tHit_organism_reference\tHit_subject\tHit_category\tState\tTotal_contributing_samples\tTotal_aligned_reads\t${tab_separated_sample_list}" > "$consensus_output_dir/Consensus_accessions.tsv"

	unset consensus_acc_all_records
	declare -g -A consensus_acc_all_records
	created_consensus_genomes=0

	# Extracts the State numbers as keys, 
	# sorts them numerically (ascending order),
	# and then iterates over the States

	while read -r i; do
		echo ""
    	echo ">>> Cross-referencing contigs from sample(s) across State #${i} (Reference: ${consensus_state_to_ref[$i]})..."

    	unset consensus_acc_to_freq
    	unset consensus_acc_to_sample
    	unset consensus_acc_to_subject_name
    	declare -g -A consensus_acc_to_freq
    	declare -g -A consensus_acc_to_sample
    	declare -g -A consensus_acc_to_subject_name
    	consensus_acc_list=()

    	for sample_dir in "${samples_dir_list[@]}"; do

    		unique_accessions=0
    		sample=$(basename "$sample_dir")

    		# Make sure that the contigs file exists for the current iterable State in a given sample
    		if [[ -f "$sample_dir/outputs/${consensus_state_to_ref[$i]}_S${i}_Contigs.fasta" &&  -f "$sample_dir/outputs/${consensus_state_to_ref[$i]}_S${i}_Contigs.gff3" ]]; then

				while read -r line; do
				    # Make sure that the line is a header that starts with ">"
				    if [[ "$line" == ">"* ]]; then
				        # Strip the leading '>' character from the string
				        # and the following descriptions that follow the accession
				        header="${line#>}"
				        acc="${header%% *}"

				        # If the accession was not attributed previously, add it!
				        if [[ ! -v consensus_acc_to_freq["$acc"] ]]; then
				        	## Extract the subject name that corresponds to the accession from "rep_records.tsv" (from the first sample it finds):
				        	# The lookup column is 11 (Hit_acc_ID)
				        	# The extraction column is 21 (Hit_subject)
				        	# Once the first match is encountered, "exit" command forces "awk" to quit and skip all other matches (if there are any.)
				        	# This saves computation time and prevents multiple/duplicate matches (despite having the same accession IDs.)
				        	rep_records_tsv="$sample_dir/outputs/rep_records.tsv"
				        	subject_name_of_acc=$(awk -v acc="$acc" -F'\t' '$11 == acc {print $21; exit}' "$rep_records_tsv")
				        	consensus_acc_to_freq["$acc"]=0
				        	consensus_acc_to_sample["$acc"]="$sample_dir"
				        	consensus_acc_to_subject_name["$acc"]="$subject_name_of_acc"
				        	((unique_accessions++))
				        	consensus_acc_list+=("$acc")
				        fi

						consensus_acc_to_freq["$acc"]="$((consensus_acc_to_freq["$acc"] + 1))"
				    fi

				done < "$sample_dir/outputs/${consensus_state_to_ref[$i]}_S${i}_Contigs.fasta"

				if [[ "$unique_accessions" -gt 0 ]]; then
					echo "* Sample '$sample' has contributed ${unique_accessions} unique accession(s) to the S${i} Consensus Contigs genome."
				else
					echo "* Sample '$sample' didn't contribute any unique accessions to the S${i} Consensus Contigs genome - 0 accessions."
				fi
			else
				echo "* Skipping sample '$sample' for State #${i} because it doesn't contain any contigs with FASTA or GFF3 files."
			fi

		done

		# Make sure that CURATE finds at least one accession from the current State
		if [[ "${#consensus_acc_to_sample[@]}" -gt 0 ]]; then

			consensus_genome_gff3="Consensus_${consensus_state_to_ref[$i]}_S${i}_Contigs.gff3"
			consensus_genome_fasta="Consensus_${consensus_state_to_ref[$i]}_S${i}_Contigs.fasta"
			consensus_genome_prefix="Consensus_${consensus_state_to_ref[$i]}_S${i}_Contigs"

			> "$consensus_output_dir/$consensus_genome_fasta"
			echo -e "##gff-version 3" > "$consensus_output_dir/$consensus_genome_gff3"
			> "$consensus_output_dir/seq_regions.tmp"
			> "$consensus_output_dir/annotations.tmp"

			echo -e "#!genome-build CURATE-built Consensus ${consensus_state_to_ref[$i]} Reference ${req_type}" > "$consensus_output_dir/metadata.tmp"
			echo -e "#!genome-version Contigs-based genome [State #${i}]" >> "$consensus_output_dir/metadata.tmp"
			echo -e "#!genome-date $(date +%Y-%m)" >> "$consensus_output_dir/metadata.tmp"

			echo ">> Building '$consensus_genome_prefix' (FASTA + GFF3) from ${#consensus_acc_to_sample[@]} total-select accessions ..."

			### NEWER VERSION:
			# Here, one loop is sufficient to capture all accessions - each from its relevant sample directory
			# This version should prevent annotation duplicates.
			for acc in "${consensus_acc_list[@]}"; do
				sample_dir="${consensus_acc_to_sample["$acc"]}"
				sample=$(basename "$sample_dir")

				## Retrieve the FASTA sequence block (starting from the header to the sequence)
				awk -v target="$acc" 'BEGIN{RS=">"; ORS=""} $0 ~ "^"target"([ \t\n\r]|$)" {print ">" $0; exit}' "$sample_dir/outputs/${consensus_state_to_ref[$i]}_S${i}_Contigs.fasta" >> "$consensus_output_dir/$consensus_genome_fasta"

				## Retrieve the sequence regions and annotations from the GFF3 and export them to temporary GFF3 files
				count_seq_regions_per_acc=$(grep -c "^##sequence-region   $acc" "$sample_dir/outputs/${consensus_state_to_ref[$i]}_S${i}_Contigs.gff3")
				count_annotations_per_acc=$(grep -v "^#" "$sample_dir/outputs/${consensus_state_to_ref[$i]}_S${i}_Contigs.gff3" | grep -c "$acc")
				
				if [[ "$count_seq_regions_per_acc" -gt 1 || "$count_annotations_per_acc" -gt 1 ]]; then
					echo "* Notice! Sample '${sample}' has some GFF3 duplicates for Accession '${acc}'. The duplicates will be excluded from concatenation:"
					echo "  - ${count_seq_regions_per_acc} sequence region(s) found ($((count_seq_regions_per_acc - 1)) duplicates will be excluded)"
					echo "  - ${count_annotations_per_acc} annotation(s) found ($((count_annotations_per_acc - 1)) duplicates will be excluded)"
				fi

				grep -m 1 "^##sequence-region   $acc" "$sample_dir/outputs/${consensus_state_to_ref[$i]}_S${i}_Contigs.gff3" >> "$consensus_output_dir/seq_regions.tmp"
				grep -v "^#" "$sample_dir/outputs/${consensus_state_to_ref[$i]}_S${i}_Contigs.gff3" | grep -m 1 "$acc" >> "$consensus_output_dir/annotations.tmp"
			done

			## Build the Consensus Contigs GFF3 genome, in the following order:
			# - GFF3-version (header)
			# - Sequence regions
			# - Metadata
			# - Annotations
			cat "$consensus_output_dir/seq_regions.tmp" "$consensus_output_dir/metadata.tmp" "$consensus_output_dir/annotations.tmp" >> "$consensus_output_dir/$consensus_genome_gff3"

			# Remove temporary GFF3-related files
			rm "$consensus_output_dir/seq_regions.tmp" "$consensus_output_dir/metadata.tmp" "$consensus_output_dir/annotations.tmp"

			acc_fasta_count=$(grep -c ">" "$consensus_output_dir/$consensus_genome_fasta")
			acc_gff3_count=$(grep -c "##sequence-region" "$consensus_output_dir/$consensus_genome_gff3")

			if [[ "$acc_fasta_count" == "${#consensus_acc_to_sample[@]}" && "$acc_gff3_count" == "${#consensus_acc_to_sample[@]}" ]]; then
				echo "* Success! '$consensus_genome_prefix' was successfully created, containing ${#consensus_acc_to_sample[@]} requested accession(s)."
			else
				echo "* Error! '$consensus_genome_prefix' has $acc_fasta_count FASTA accession(s) and $acc_gff3_count GFF3 accession(s)."
				echo "  This goes against the expected outcome of ${#consensus_acc_to_sample[@]} accession(s) for both files."
				echo "  Please investigate this file manually."
			fi

			((created_consensus_genomes++))

			echo ""
			echo ">> Preparing to extract aligned read counts from based on ${#consensus_acc_list[@]} accession(s) and ${#samples_dir_list[@]} sample(s) from State #${i}..."

			# Create TSVs for recording the number of aligned reads per contig (per sample)
			# Number of aligned reads = Number of unique reads that have at least one alignment to the contig reference
			mkdir -p "$consensus_output_dir/tmp/"

			temp_tsv_count=0
			extracted_temp_tsv_count=0
			for sample_dir in "${samples_dir_list[@]}"; do
				sample=$(basename "$sample_dir")
				mapped_bam="$sample_dir/outputs/Mapped_S${i}.bam"
				mapped_bam_tsv="$consensus_output_dir/tmp/${sample}_Mapped_S${i}.bam.tsv"
				((temp_tsv_count++))

				if [[ -f "$mapped_bam" ]]; then
					if [[ -s "$mapped_bam_tsv" && -f "$mapped_bam_tsv" ]]; then
						echo "* Extracted existing aligned read counts file '${sample}_Mapped_S${i}.bam.tsv' from sample '$sample'; skipping extraction for this sample... (Progress: ${temp_tsv_count}/${#samples_dir_list[@]} sample(s))"
					else
						# OLD method:
						# Alphabetically sorts all text strings on disk to group duplicates together
						# Multi-pass (stream >> write to disk >> sort >> reads back >> count) -- very inefficient.
						# This results in a high disk usage, resulting in slower Consensus run (this creates bottleneck.)
						# samtools view -F 4 "$mapped_bam" \
						# | awk '{print $3"\t"$1}' \
						# | sort -u -k1,2 \
						# | awk '{count[$1]++} END {for(c in count) print c"\t"count[c]}' \
						# > "$consensus_output_dir/tmp/${sample}_Mapped_S${i}.bam.tsv"

						# NEW method:
						# Relies on BAM file's coordinate sorting and adjacent read IDs.
						# - If a read maps to the exact contig multiple times, it will be collapsed.
						# - If a read maps to different positions
						# The advantage of this method is that it requires only one hashtable to be stored in memory
						# Example:
						# Column 1 (Read ID)  Column 2 (Flag)  Column 3 (Contig)
						# SRR#.### [FLAG] ACC1234

						## Here, we have a Python block-of-code which handles lookups and memory scaling more efficiently
						samtools view -F 4 "$mapped_bam" \
						| python -c '
import sys

counts = {}
seen = set()
current_contig = None

for line in sys.stdin:
    # 1. Clean the line endings and slice strictly up to column 3
    # Here, maxsplit=3, which splits the "parts" list to four terms:
    # parts[0] - "read_ID" (Column 1)
    # parts[1] - "flag" (Column 2; integer mapping flag)
    # parts[2] - "contig_id" (Column 3; chromosome/contig name)
    # parts[3] - string containing Columns 4-11
    parts = line.rstrip("\n").split("\t", 3)
    if len(parts) < 3:
        continue

    # 2. Map variables explicitly to their precise array positions
    read_id = parts[0]
    contig_id = parts[2]

    # 3. Handle coordinate-sorted chromosome flushes
    if contig_id != current_contig:
        seen.clear()
        current_contig = contig_id

    # 4. Count unique elements
    if read_id not in seen:
        seen.add(read_id)
        counts[contig_id] = counts.get(contig_id, 0) + 1

# 5. Output the single table at the very end
for contig, count in sorted(counts.items()):
    print(f"{contig}\t{count}")
' > "$consensus_output_dir/tmp/${sample}_Mapped_S${i}.bam.tsv"

						echo "* Extracted [new] aligned read counts from sample '$sample' to ${sample}_Mapped_S${i}.bam.tsv' (Progress: ${temp_tsv_count}/${#samples_dir_list[@]} sample(s))"
					fi

					((extracted_temp_tsv_count++))

				else
					echo "* Skipping sample '$sample' because it doesn't contain 'Mapped_S${i}.bam'... (Progress: ${temp_tsv_count}/${#samples_dir_list[@]} sample(s))"
				fi
			done

			if [[ "$extracted_temp_tsv_count" -gt 0 ]]; then
				echo "^^ Successfully extracted aligned read counts to ${extracted_temp_tsv_count} TSV file(s) (each per sample), based on State #${i}."
				echo "   They will be passed on to 'Consensus_accessions.tsv'."
			else
				echo "^^ No aligned read counts were detected in any 'Mapped_S${i}.bam' file across any sample in State #${i}."
				echo "   Therefore, 'Consensus_accessions.tsv' will skip the counts from this state."
			fi
			
			### Create 'Consensus_accessions.tsv'

			echo ""
			echo ">> Updating 'Consensus_accessions.tsv' based on ${#consensus_acc_list[@]} accession(s) and ${#samples_dir_list[@]} sample(s) from State #${i}..."

			for acc in "${consensus_acc_list[@]}"; do

				# Each accession is cross-referenced against different samples to
				# check how frequent it is across specific samples

				values_per_acc=()
				total_aligned_reads_per_acc=0
				total_contributing_samples_per_acc=0

				## Retrieve the sequence length based on "rep_records.tsv":
				# - Find the [query] hit accession in Column 11 (lookup column)
				# - Based on match, retrieve the corresponding row-value of the hit accession length in Column 14
				# After the first match encounter, exit - to save computation time (and also since the matches are the same.)

				sample_dir="${consensus_acc_to_sample["$acc"]}"
				rep_records_tsv="$sample_dir/outputs/rep_records.tsv"
				seq_length=$(awk -F'\t' -v acc="$acc" '$11 == acc {print $14; exit}' "$rep_records_tsv")

				for sample_dir in "${samples_dir_list[@]}"; do

					## Newer check: Check how many reads align to every contig
					sample=$(basename "$sample_dir")
					mapped_bam_tsv="$consensus_output_dir/tmp/${sample}_Mapped_S${i}.bam.tsv"
					if [[ -f "$mapped_bam_tsv" ]]; then
						aligned_reads_to_acc=$(awk -v acc="$acc" -F'\t' 'BEGIN {count=0} $1 == acc {count = $2} END {print count}' "$mapped_bam_tsv")
					else
						aligned_reads_to_acc=0
					fi

					# If there are aligned reads (at least one aligned read), in at least one sample,
					# increment it to the total frequency count
					if [[ "$aligned_reads_to_acc" -gt 0 ]]; then
						((total_contributing_samples_per_acc++))
						total_aligned_reads_per_acc=$((total_aligned_reads_per_acc + aligned_reads_to_acc))
					fi

					## A list that tracks the number of reads that align to a specific contig in every specific sample
					values_per_acc+=("$aligned_reads_to_acc")
				done

				## Assign the Hit Category to the contig:
				hit_subject="${consensus_acc_to_subject_name["$acc"]}"
				# hit_subject="Mus musculus clone BAC_44M11 genomic sequence"
				
				classified_hit_category="Unclassified"
			    hit_subject_lowercase="${hit_subject,,}" # Lowercase for case insensitivity

				# Parse categories split by comma
			    IFS=',' read -ra category_and_regex <<< "$hit_categories"
				for entry in "${category_and_regex[@]}"; do
				    category="${entry%%=*}"
				    regex_rules="${entry#*=}"
				    
				    # Strip any literal parentheses from the string so they don't break string matching
				    clean_rules=$(echo "$regex_rules" | tr -d '()')

				    # =================================================================
				    # PASS 1: Check if the user specified an explicit AND group first, 
				    # like: (A|B)&C  --> This implies AND is the outer layer.
				    # =================================================================
				    if [[ "$regex_rules" =~ \).*\& || "$regex_rules" =~ \&.*\( ]]; then
				        
				        IFS='&' read -ra and_terms <<< "$clean_rules"
				        and_matches=0
				        
				        for and_group in "${and_terms[@]}"; do
				            IFS='|' read -ra or_terms <<< "$and_group"
				            or_matched=0
				            
				            for term in "${or_terms[@]}"; do
				                term="${term##[[:space:]]}" # strip spaces
				                term="${term%%[[:space:]]}"
				                
				                if [[ "$hit_subject_lowercase" == *"$term"* ]]; then
				                    or_matched=1
				                    break # One OR match is enough for this group
				                fi
				            done
				            
				            if [[ $or_matched -eq 1 ]]; then
				                ((and_matches++))
				            fi
				        done
				        
				        if [[ "$and_matches" -eq "${#and_terms[@]}" ]]; then
				            classified_hit_category="$category"
				            break # Match found! Stop evaluating other categories
				        fi

				    # =================================================================
				    # PASS 2: Standard Fallback (OR takes top priority)
				    # Example: A|B&C  --> Evaluates as A OR (B AND C)
				    # =================================================================
				    else
				        IFS='|' read -ra or_terms <<< "$clean_rules"
				        
				        for or_group in "${or_terms[@]}"; do
				            IFS='&' read -ra and_terms <<< "$or_group"
				            and_matches=0 # CRITICAL: Reset inside the loop!
				            
				            for term in "${and_terms[@]}"; do
				                term="${term##[[:space:]]}"
				                term="${term%%[[:space:]]}"
				                
				                if [[ "$hit_subject_lowercase" == *"$term"* ]]; then
				                    ((and_matches++))
				                fi
				            done
				            
				            if [[ "$and_matches" -eq "${#and_terms[@]}" ]]; then
				                classified_hit_category="$category"
				                break 2 # Match found! Break both loops
				            fi
				        done
				    fi
				done

				record_id=$((${#consensus_acc_all_records[@]} + 1))
				#           #Record_ID #Acc #Acc_length #Hit_organism_reference         #Hit_subject                             #Hit_category            #State #Total_contributing_samples       #Total_aligned_reads           #[Number of aligned reads per sample]
				record_str="$record_id $acc $seq_length ${consensus_state_to_ref["$i"]} ${consensus_acc_to_subject_name["$acc"]} $classified_hit_category $i ${total_contributing_samples_per_acc} ${total_aligned_reads_per_acc} ${values_per_acc[*]}"

				tab_separated_record=$(echo "$record_str" | tr ' ' '\t')
				consensus_acc_all_records["$record_id"]="$tab_separated_record"

				echo -e "$tab_separated_record" >> "$consensus_output_dir/Consensus_accessions.tsv"

			done < "$consensus_output_dir/$consensus_genome_fasta"

			# Clean up the temporary TSV files
			# cleanup_temp_tsvs=0
			# for sample_dir in "${samples_dir_list[@]}"; do
			# 	sample=$(basename "$sample_dir")
			# 	mapped_bam_tsv="$consensus_output_dir/tmp/${sample}_Mapped_S${i}.bam.tsv"
			# 	if [[ -f "$mapped_bam_tsv" ]]; then
			# 		rm "$mapped_bam_tsv"
			# 		((cleanup_temp_tsvs++))
			# 	fi
			# done

			# if [[ "$cleanup_temp_tsvs" -gt 0 ]]; then
			# 	echo "* Cleaned up ${cleanup_temp_tsvs} TSV files of aligned read counts - '[sample]_Mapped_S${i}.bam.tsv'"
			# else
			# 	echo "* TSV files of aligned read counts based on '[sample]_Mapped_S${i}.bam.tsv' were not cleaned up!"
			# fi

		else
			echo "* Skipping State #${i} because CURATE couldn't find any accessions across all samples."
		fi

	done < <(printf "%s\n" "${!consensus_state_to_ref[@]}" | sort -n)

	echo ""

	lines_in_consensus_accessions_tsv=$(wc -l < "$consensus_output_dir/Consensus_accessions.tsv" )
	if [[ "$lines_in_consensus_accessions_tsv" -eq "$((${#consensus_acc_all_records[@]} + 1))" ]]; then
		echo "* Success! 'Consensus_accessions.tsv' is ready, containing ${#consensus_acc_all_records[@]} accession(s)."
	else
		echo "* Error! 'Consensus_accessions.tsv' has $((lines_in_consensus_accessions_tsv - 1)) accessions, and CURATE expected it to have ${#consensus_acc_all_records[@]} accessions."
		echo "  Please investigate this file manually."
	fi
		
	if [[ "$created_consensus_genomes" -eq "$((consensus_last_genome_state + 1))" ]]; then
		echo "* Success! ${created_consensus_genomes} consensus genome(s) have been created."
	else
		echo "* Error! ${created_consensus_genomes} consensus genome(s) were created."
		echo "  However, CURATE has expected to create $((consensus_last_genome_state + 1)) consenus genome(s)."
		echo "  Please check this manually."
	fi
	
	### Create "Consensus_mapping_results.tsv":

	consensus_mapping_results_tsv="Consensus_mapping_results.tsv"
	columns_in_mapping_results_tsv="Consensus_ID\tOrigin_sample\tAssembly\tSTAR_runtype\tOrganism_reference\tRef_estimated_len\tRef_FASTA_sequences\tRef_GFF3_unique_annotations\tRef_GFF3_total_annotations\tTotal_input_reads\tTotal_mapped_reads\tMapped_unique\tMulti_mapped\tMapped_too_many_loci\tTotal_unmapped_reads\tUnmapped_too_short\tUnmapped_too_many_mismatches\tUnmapped_other"

	echo ""
	echo ">> Creating '$consensus_mapping_results_tsv'... Cross-referencing alignment and mapping data from ${#samples_dir_list[@]} sample(s)..."

	echo -e "$columns_in_mapping_results_tsv" > "$consensus_output_dir/$consensus_mapping_results_tsv"

	total_records_count=0
	contributing_samples=0
	for sample_dir in "${samples_dir_list[@]}"; do
		sample=$(basename "$sample_dir")
		path_to_mapping_results_tsv="$sample_dir/outputs/mapping_results.tsv"

		## This commnad shifts the entire "mapping_results.tsv" table by two columns to the right - allowing us to add:
		## - Consensus_ID --> A global identifier/counter that helps to distinguish all alignments
		## - Origin_sample --> The original sample that the mapping results were taken from
		## Finally, this facilitates the concatenation of all tables, while de-multiplexing the results and merge them from all samples in a Consensus view.

		records_count_per_sample=$(awk 'END {print NR-1}' "$path_to_mapping_results_tsv")
		if [[ "$records_count_per_sample" -gt 0 ]]; then
			awk -v sample="$sample" -v total_records_count="$total_records_count" 'BEGIN {FS="\t"; OFS="\t"} NR>1 {print total_records_count+NR-1, sample, $0}' "$path_to_mapping_results_tsv" >> "$consensus_output_dir/$consensus_mapping_results_tsv"
			total_records_count=$((total_records_count + records_count_per_sample))
			((contributing_samples++))
			echo "  * Extracted ${records_count_per_sample} alignment(s) from '$sample'"
		else
			echo "  * Skipping '$sample' because it has no alignment(s)..."
		fi

	done

	if [[ "$total_records_count" -gt 0 ]]; then
		echo "* Success! '${consensus_mapping_results_tsv}' is ready, containing ${total_records_count} alignment(s) (from ${contributing_samples}/${#samples_dir_list[@]} sample(s))."
	else
		echo "* Notice! No alignments were found across any of the ${#samples_dir_list[@]} sample(s). Therefore, '${consensus_mapping_results_tsv}' won't be created."
		rm -f "$consensus_output_dir/$consensus_mapping_results_tsv"
	fi

	### Create "Consensus_assemblies.tsv":

	consensus_assemblies_tsv="Consensus_assemblies.tsv"
	columns_in_assemblies_tsv="Consensus_ID\tOrigin_sample\tState\tOld_assembly\tNew_assembly\tOrganism_reference\tTaxID_reference\tBLAST_type\tHit_type\tDatabase\tClassification_attempts\tDerivative_seqs\tQuery_seqs\tClassified_seqs\tExplained_seqs\tIncorporated_seqs\tUnincorporated_seqs\tFailed_seqs\tUnclassified_seqs\tUnexplained_seqs\tClassified_reads\tExplained_reads\tIncorporated_reads\tUnincorporated_reads\tFailed_reads\tUnclassified_reads\tUnexplained_reads\tFailed_enrichment\tUnclassified_enrichment\tUnexplained_enrichment\tTotal_hits\tMean_hits\tGenome_expansion\tRetrieved_acc_seqs\tRequested_acc_seqs\tRepresented_overrep_seqs"

	echo ""
	echo ">> Creating '$consensus_assemblies_tsv'... Cross-referencing assemblies from ${#samples_dir_list[@]} sample(s)..."

	echo -e "$columns_in_assemblies_tsv" > "$consensus_output_dir/$consensus_assemblies_tsv"

	total_records_count=0
	contributing_samples=0
	for sample_dir in "${samples_dir_list[@]}"; do
		sample=$(basename "$sample_dir")
		path_to_assemblies_tsv="$sample_dir/outputs/Assemblies.tsv"

		## This commnad shifts the entire "Assemblies.tsv" table by two columns to the right - allowing us to add:
		## - Consensus_ID --> A global identifier/counter that helps to distinguish all assemblies
		## - Origin_sample --> The original sample that the assemblies results were taken from
		## Finally, this facilitates the concatenation of all tables, while de-multiplexing the results and merge them from all samples in a Consensus view.

		records_count_per_sample=$(awk 'END {print NR-1}' "$path_to_assemblies_tsv")
		if [[ "$records_count_per_sample" -gt 0 ]]; then
			awk -v sample="$sample" -v total_records_count="$total_records_count" 'BEGIN {FS="\t"; OFS="\t"} NR>1 {print total_records_count+NR-1, sample, $0}' "$path_to_assemblies_tsv" >> "$consensus_output_dir/$consensus_assemblies_tsv"
			total_records_count=$((total_records_count + records_count_per_sample))
			((contributing_samples++))
			echo "  * Extracted ${records_count_per_sample} assemblies from '$sample'"
		else
			echo "  * Skipping '$sample' because it has no assemblies..."
		fi

	done

	if [[ "$total_records_count" -gt 0 ]]; then
		echo "* Success! '${consensus_assemblies_tsv}' is ready, containing ${total_records_count} assemblies (from ${contributing_samples}/${#samples_dir_list[@]} sample(s))."
	else
		echo "* Notice! No assemblies were found across any of the ${#samples_dir_list[@]} sample(s). Therefore, '${consensus_assemblies_tsv}' won't be created."
		rm -f "$consensus_output_dir/$consensus_assemblies_tsv"
	fi

	### Create "Consensus_assemblies_cumulative.tsv":
	
	consensus_assemblies_cumulative_tsv="Consensus_assemblies_cumulative.tsv"
	columns_in_assemblies_cumulative_tsv="Consensus_ID\tOrigin_sample\tState\tOrganism_reference\tTaxID_reference\tBLAST_type\tHit_type\tDatabase\tClassification_attempts\tDerivative_seqs\tQuery_seqs\tClassified_seqs\tExplained_seqs\tIncorporated_seqs\tUnincorporated_seqs\tFailed_seqs\tUnclassified_seqs\tUnexplained_seqs\tClassified_reads\tExplained_reads\tIncorporated_reads\tUnincorporated_reads\tFailed_reads\tUnclassified_reads\tUnexplained_reads\tTotal_hits\tMean_hits"

	echo ""
	echo ">> Creating '$consensus_assemblies_cumulative_tsv'... Cross-referencing assemblies from ${#samples_dir_list[@]} sample(s)..."

	echo -e "$columns_in_assemblies_cumulative_tsv" > "$consensus_output_dir/$consensus_assemblies_cumulative_tsv"

	total_records_count=0
	contributing_samples=0
	for sample_dir in "${samples_dir_list[@]}"; do
		sample=$(basename "$sample_dir")
		path_to_assemblies_cumulative_tsv="$sample_dir/outputs/Assemblies_cumulative.tsv"

		## This commnad shifts the entire "Assemblies_cumulative.tsv" table by two columns to the right - allowing us to add:
		## - Consensus_ID --> A global identifier/counter that helps to distinguish all assembly states
		## - Origin_sample --> The original sample that the assemblies results were taken from
		## Finally, this facilitates the concatenation of all tables, while de-multiplexing the results and merge them from all samples in a Consensus view.

		records_count_per_sample=$(awk 'END {print NR-1}' "$path_to_assemblies_tsv")
		if [[ "$records_count_per_sample" -gt 0 ]]; then
			awk -v sample="$sample" -v total_records_count="$total_records_count" 'BEGIN {FS="\t"; OFS="\t"} NR>1 {print total_records_count+NR-1, sample, $0}' "$path_to_assemblies_cumulative_tsv" >> "$consensus_output_dir/$consensus_assemblies_cumulative_tsv"
			total_records_count=$((total_records_count + records_count_per_sample))
			((contributing_samples++))
			echo "  * Extracted ${records_count_per_sample} assemblies from '$sample'"
		else
			echo "  * Skipping '$sample' because it has no assemblies..."
		fi

	done

	if [[ "$total_records_count" -gt 0 ]]; then
		echo "* Success! '${consensus_assemblies_cumulative_tsv}' is ready, containing ${total_records_count} assembly states (from ${contributing_samples}/${#samples_dir_list[@]} sample(s))."
	else
		echo "* Notice! No assembly states were found across any of the ${#samples_dir_list[@]} sample(s). Therefore, '${consensus_assemblies_cumulative_tsv}' won't be created."
		rm -f "$consensus_output_dir/$consensus_assemblies_cumulative_tsv"
	fi

	### Create "Consensus_rep_records.tsv" and "Consensus_der_records.tsv":

	for records_tsv in "rep_records.tsv" "der_records.tsv"; do

		if [[ "$records_tsv" == "rep_records.tsv" ]]; then
			type="representative"
			consensus_records_tsv="Consensus_rep_records.tsv"
			columns_in_records_tsv="Consensus_ID\tOrigin_sample\tRecord_ID\tOverrep_seq\tOrigin_assembly\tClassified_assembly\tCollapsed_derivatives\tFrequency\tExplained\tIncorporated\tQuery_length\tAttempt\tHit_acc_ID\tHit_type\tHit_source\tHit_acc_length\tAlignment_length\tQuery_coverage\tIdentity\tE_value\tBit_score\tHit_organism_reference\tHit_subject"
		else
			type="derivative"
			consensus_records_tsv="Consensus_der_records.tsv"
			columns_in_records_tsv="Consensus_ID\tOrigin_sample\tRecord_ID\tOverrep_seq\tOrigin_assembly\tRepresentatives_count\tFrequency"
		fi

		echo ""
		echo ">> Creating '$consensus_records_tsv'... Cross-referencing ${type} sequences data from ${#samples_dir_list[@]} sample(s)..."

		echo -e "$columns_in_records_tsv" > "$consensus_output_dir/$consensus_records_tsv"

		total_records_count=0
		contributing_samples=0
		for sample_dir in "${samples_dir_list[@]}"; do
			sample=$(basename "$sample_dir")
			path_to_records_tsv="$sample_dir/outputs/$records_tsv"

			## This commnad shifts the entire "rep_records.tsv" and "der_records.tsv" that are extracted from each sample
			## by two columns to the right - allowing us to add:
			## - Consensus_ID --> A global identifier/counter that helps to distinguish all overrepresented sequences
			##   ^^ This is based on a global record counter, called "total_records_count".
			##      It plugs-in the last total value to every new TSV table that it concatenates.
			## - Origin_sample --> The original sample that the overrepresented sequence was taken from
			## Finally, this facilitates the concatenation of all tables, while de-multiplexing the overrepresented sequences and merge them from all samples in a Consensus view.

			records_count_per_sample=$(awk 'END {print NR-1}' "$path_to_records_tsv")
			if [[ "$records_count_per_sample" -gt 0 ]]; then
				awk -v sample="$sample" -v total_records_count="$total_records_count" 'BEGIN {FS="\t"; OFS="\t"} NR>1 {print total_records_count+NR-1, sample, $0}' "$path_to_records_tsv" >> "$consensus_output_dir/$consensus_records_tsv"
				total_records_count=$((total_records_count + records_count_per_sample))
				((contributing_samples++))
				echo "  * Extracted ${records_count_per_sample} ${type} record(s) from '$sample'"
			else
				echo "  * Skipping '$sample' because it has no ${type} record(s)..."
			fi

		done

		if [[ "$total_records_count" -gt 0 ]]; then
			echo "* Success! '${consensus_records_tsv}' is ready, containing ${total_records_count} ${type} record(s) (from ${contributing_samples}/${#samples_dir_list[@]} sample(s))."
		else
			echo "* Notice! No ${type} records were found across any of the ${#samples_dir_list[@]} sample(s). Therefore, '${consensus_records_tsv}' won't be created."
			rm -f "$consensus_output_dir/$consensus_records_tsv"
		fi

	done

	#### NEW Consensus_report.tsv:

	### Create "Consensus_report.tsv"

	## Sample Total_reads_count S0_G0_unmapped FastP Trimmomatic MinLength ... N_Content S0_G1_unmapped S0_G2_unmapped ... Dropped_preprocessing Dropped_unmapped Total_dropped

	echo ">> Creating 'Consensus_report.tsv'..."
	echo "* Verifying that all samples have been running identical Preprocessing utilities..."

	# consensus_preprocessing_mapping_tsv="$consensus_output_dir/Consensus_preprocessing_mapping.tsv"

	# Validate that each sample has the same preprocessing utilities (in the same order)
	# Create a list of consensus assemblies, based on the contribution of all
	# Use a validation loop to:
	# - Extract the list of all used Preprocessing utilities, and make sure they *fully match* across samples
	# - Extract the list of all assemblies, and make sure they *fully match* across samples
	ref_utility_list=()
	all_samples_assembly_list=()
	consensus_assembly_list=()
	pass_consensus_reads_analysis=true

	for sample_dir in "${samples_dir_list[@]}"; do
		sample=$(basename "$sample_dir")
		preprocessing_tsv="$sample_dir/outputs/Preprocessing.tsv"
		mapping_results_tsv="$sample_dir/outputs/mapping_results.tsv"	

		mapfile -t utility_list < <(awk -F'\t' 'NR >= 2 {print $2}' "$preprocessing_tsv")
		mapfile -t sample_assembly_list < <(awk -F'\t' 'NR >= 2 {print $1}' "$mapping_results_tsv")

		all_samples_assembly_list+=("${sample_assembly_list[@]}")

		if [[ "${#ref_utility_list[@]}" -eq 0 ]]; then
			ref_utility_list=("${utility_list[@]}")
		fi

		if [[ "${ref_utility_list[*]}" != "${utility_list[*]}" ]]; then
			pass_consensus_reads_analysis=false
			echo "* Error! Sample '$sample' has ran different Preprocessing utilites compared to the expected first-scanned sample."
			echo "    Expected ${#ref_utility_list[@]} utilities in this order:"
			echo "      '${ref_utility_list[*]}'"
			echo "    Observed ${#utility_list[@]} utilities in this order:"
			echo "      '${utility_list[*]}'"
			echo ""
			echo "  Please make sure that all samples have been running the same Preprocessing utilities and in the same expected order."
		fi
	done

	mapfile -t consensus_assembly_list < <(printf "%s\n" "${all_samples_assembly_list[@]}" | sort -u)

	if [[ "${#consensus_assembly_list[@]}" -eq 0 ]]; then
		echo "* Error! No samples across ${#} were traced to run at least one STAR run."
		echo "  Please investigate this manually - every sample must have this run (a minimal requirement for CURATE's Sample Processing)."
	fi

	if [[ "$pass_consensus_reads_analysis" == true ]]; then
		echo "* Successfully verified that there were ${#ref_utility_list[@]} identical preprocessing utilities for all samples, as follows:"
		echo "    >> ${ref_utility_list[*]}"
		echo ""
		echo "* Cross-referencing data from ${#samples_dir_list[@]} sample(s) to create 'Consensus_report.tsv'..."

		consensus_report_tsv="$consensus_output_dir/Consensus_report.tsv"

		consensus_assembly_list_unmapped=()

		for assembly in "${consensus_assembly_list[@]}"; do
			if [[ "$assembly" != "S0_G0" ]]; then
				consensus_assembly_list_unmapped+=("Unmapped_${assembly}")
			fi
		done
	
		# tab_separated_ref_utility_list=$(IFS=$'\t'; echo "${ref_utility_list[*]}")
		# tab_separated_consensus_assembly_list=$(IFS=$'\t'; echo "${consensus_assembly_list_unmapped[*]}")

		## NEW VERSION:
		cols_c_report=(
			"Sample" #1; without .fastq/.fq extension
			"Duration_longformat" #2; duration in long format (hours, min, sec)
			"Duration_sec" #3; duration in seconds
			"Job_start" #4;
			"Job_end" #5;
			"Peak_RAM_KB"
			"Peak_RAM_GB"
			"Total_reads_count" #6; original read count
			"Primary_organism_reference" #7;
			"Unmapped_S0_G0" #8;
			"${ref_utility_list[@]}" #[9-18] (10 utilities default); Contains a dynamic array that will expand in their order
			"Unmapped_suspected_Unknown" #19
			"${consensus_assembly_list_unmapped[@]}" #[20-(20+N-1)] (N number of genome assemblies)
			"Unmapped.final" # Displays the number of the per-sample-specific final-assembly unmapped reads (excluding S2)
			"Unmapped_S2"
			"Preprocessing_counts" #20+N; total reads that were dropped during preprocessing (excluding suspected signal classification)
			"Unmapped_suspected_polyA_counts" #21+N; read counts that are suspected to have polyA regions
			"Unmapped_suspected_polyA_RC_counts" #22+N; read counts that are suspected have polyA RC regions
			"Primary_S0_G0_mapping_counts" #23+N; total reads that were dropped during mapping (including after suspected signal classification)
			"Consecutive_S0_mapping_counts"
			"Consecutive_S1_mapping_counts"
			"Total_dropped" #24+N; total reads that were dropped (cumulatively) during both preprocessing and mapping 
			"Total_preprocessing_utilities" #25+N;
			"Total_states" #26+N;
			"Last_state" #27+N;
			"Total_genome_outputs"
			"Total_assemblies" #28+N;
			"Total_genome_assemblies" #29+N;
			"Total_protein_assemblies" #30+N;
			"Last_assembly" #31+N;
			"Last_genome_assembly" #32+N;
			"S0_derivative_seqs" #33+N;
			"S0_query_seqs" #34+N;
			"S0_classified_seqs" #35+N;
			"S0_explained_seqs" #36+N;
			"S0_incorporated_seqs" #37+N;
			"S0_unincorporated_seqs" #38+N;
			"S0_failed_seqs" #39+N;
			"S0_unclassified_seqs" #40+N;
			"S0_unexplained_seqs" #41+N;
			"S0_classified_reads" #42+N;
			"S0_explained_reads" #43+N;
			"S0_incorporated_reads" #44+N;
			"S0_unincorporated_reads" #45+N;
			"S0_failed_reads" #46+N;
			"S0_unclassified_reads" #47+N;
			"S0_unexplained_reads" #48+N;
			"S0_total_hits" #49+N;
			"S0_mean_hits" #50+N;
			"S0_contigs" #51+N;
			"Total_derivative_seqs" #52+N;
			"Total_query_seqs" #53+N;
			"Total_classified_seqs" #54+N;
			"Total_explained_seqs" #55+N;
			"Total_incorporated_seqs" #56+N;
			"Total_unincorporated_seqs" #57+N;
			"Total_failed_seqs" #58+N;
			"Total_unclassified_seqs" #59+N;
			"Total_unexplained_seqs" #60+N;
			"Total_classified_reads" #61+N;
			"Total_explained_reads" #62+N;
			"Total_incorporated_reads" #63+N;
			"Total_unincorporated_reads" #64+N;
			"Total_failed_reads" #65+N;
			"Total_unclassified_reads" #66+N;
			"Total_unexplained_reads" #67+N;
			"Total_hits" #68+N;
			"Total_mean_hits" #69+N;
			"Total_contigs" #70+N;
			"Last_assembly_derivative_seqs" #71+N
			"Last_assembly_query_seqs" #72+N
			"Last_assembly_classified_seqs" #73+N;
			"Last_assembly_explained_seqs" #74+N;
			"Last_assembly_incorporated_seqs" #75+N;
			"Last_assembly_unincorporated_seqs" #76+N;
			"Last_assembly_failed_seqs" #77+N;
			"Last_assembly_unclassified_seqs" #78+N;
			"Last_assembly_unexplained_seqs" #79+N:
			"Last_assembly_classified_reads" #80+N;
			"Last_assembly_explained_reads" #81+N;
			"Last_assembly_incorporated_reads" #82+N;
			"Last_assembly_unincorporated_reads" #83+N;
			"Last_assembly_failed_reads" #84+N;
			"Last_assembly_unclassified_reads" #85+N;
			"Last_assembly_unexplained_reads" #86+N;
			"Last_assembly_hits" #87+N;
			"Last_assembly_mean_hits" #88+N;
			"Last_assembly_contigs" #89+N;
		)

		tab_separated_cols_c_report=$(IFS=$'\t'; echo "${cols_c_report[*]}")
		echo -e "$tab_separated_cols_c_report" > "$consensus_report_tsv"
		echo "* Expected number of columns = ${#cols_c_report[@]}"

		# echo -e "Sample\tTotal_reads_count\tUnmapped_S0_G0\t${tab_separated_ref_utility_list}\tUnmapped_suspected_Unknown\t${tab_separated_consensus_assembly_list}\tDropped_preprocessing\tDropped_mapping\tTotal_dropped" > "$consensus_preprocessing_mapping_tsv"
		samples_failed_consensus_report=()
		count_sample_report=0

		for sample_dir in "${samples_dir_list[@]}"; do
			sample=$(basename "$sample_dir")
			sample_report_tsv="$sample_dir/outputs/sample_report.tsv"
			mapping_results_tsv="$sample_dir/outputs/mapping_results.tsv"
			preprocessing_tsv="$sample_dir/outputs/Preprocessing.tsv"
			fastq_outputs_tsv="$sample_dir/outputs/fastq_outputs.tsv"
			assemblies_tsv="$sample_dir/outputs/Assemblies.tsv"
			assemblies_cumulative_tsv="$sample_dir/outputs/Assemblies_cumulative.tsv"
			assembly_stats_summary_tsv="$sample_dir/outputs/assembly_stats_summary.tsv"
			genome_outputs_tsv="$sample_dir/outputs/genome_outputs.tsv"
			job_metadata_tsv="$sample_dir/outputs/job_metadata.tsv"

			vals_c_report=()
			((count_sample_report++))

			#1; Sample
			vals_c_report+=("$sample")
			#2; Duration_longformat
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $1 == "Job_duration_longformat" {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$sample_report_tsv")")
			#3; Duration_sec
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $1 == "Job_duration_sec" {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$sample_report_tsv")")
			#4; Job_start
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $1 == "Job_start" {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$sample_report_tsv")")
			#5; Job_end
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $1 == "Job_end" {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$sample_report_tsv")")
			# Peak_RAM_KB
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $1 == "Peak_RAM_KB" {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$job_metadata_tsv")")
			# Peak_RAM_GB
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $1 == "Peak_RAM_GB" {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$job_metadata_tsv")")
			#6; Total_reads_count
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $1 == "Total_reads_count" {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$sample_report_tsv")")
			#7; Primary_organism_reference
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $1 == "S0_G0" {value = $3; exit} END {gsub(/\r|\n/, "", value); print value}' "$mapping_results_tsv")")
			#8; Unmapped_S0_G0
			c_primary_unmapped="$(awk -F'\t' 'BEGIN {value="None"} NR==2 && $1 == "S0_G0" {value = $13; exit} END {gsub(/\r|\n/, "", value); print value}' "$mapping_results_tsv")"
			vals_c_report+=("$c_primary_unmapped")
			#[9-18] (10 utilities default)
			# Retrieve the utility values (on Column 4) from "Preprocessing.tsv"
			for utility in "${ref_utility_list[@]}"; do
				vals_c_report+=("$(awk -F'\t' -v utility="$utility" 'BEGIN {value="None"} NR>=2 && $2 == utility {value = $4; exit} END {gsub(/\r|\n/, "", value); print value}' "$preprocessing_tsv")")
			done
			#19; Unmapped_suspected_Unknown
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $2 == "Unmapped_suspected_Unknown.fastq" {value = $3; exit} END {gsub(/\r|\n/, "", value); print value}' "$fastq_outputs_tsv")")
			#[20-(20+N-1)] = Unmapped_[assembly];
			# Retrieve the unmapped read count values (on Column 13) from "mapping_results.tsv"
			# based on a matching cell value in Utility (Column 1) (restricting second or higher rows)
			for assembly in "${consensus_assembly_list[@]}"; do
				if [[ "$assembly" != "S0_G0" ]]; then
					vals_c_report+=("$(awk -F'\t' -v assembly="$assembly" 'BEGIN {value="None"} NR>=2 && $1 == assembly {value = $13; exit} END {gsub(/\r|\n/, "", value); print value}' "$mapping_results_tsv")")
				fi
			done
			preprocessing_counts=$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $5} END {print sum}' "$preprocessing_tsv")
			# Unmapped.final
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && index($2, "Unmapped.final") {value = $3; exit} END {gsub(/\r|\n/, "", value); print value}' "$fastq_outputs_tsv")")
			# Unmapped_S2
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $2 == "Unmapped_S2.fastq" {value = $3; exit} END {gsub(/\r|\n/, "", value); print value}' "$fastq_outputs_tsv")")
			#20+N; Preprocessing_counts
			vals_c_report+=("$preprocessing_counts")
			#21+N; Unmapped_suspected_polyA_counts
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $2 == "Unmapped_suspected_CPA.fastq" {value = $3; exit} END {gsub(/\r|\n/, "", value); print value}' "$fastq_outputs_tsv")")
			#22+N; Unmapped_suspected_polyA_RC_counts
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $2 == "Unmapped_suspected_CPA_rc.fastq" {value = $3; exit} END {gsub(/\r|\n/, "", value); print value}' "$fastq_outputs_tsv")")
			#23+N; Primary_S0_G0_mapping_counts
			primary_mapping_counts="$(awk -F'\t' 'BEGIN {value=0} NR==2 && $1 == "S0_G0" {value = $9} END {gsub(/\r|\n/, "", value); print value}' "$mapping_results_tsv")"
			vals_c_report+=("$primary_mapping_counts")
			#23+N; Consecutive_S0_mapping_counts
			# Consecutive S0-based runs should start from line 3 (therefore: NR>=3)
			consecutive_S0_mapping_counts="$(awk -F'\t' 'BEGIN {sum=0} NR>=3 && index($1, "S0") {sum += $9} END {gsub(/\r|\n/, "", sum); print sum}' "$mapping_results_tsv")"
			vals_c_report+=("$consecutive_S0_mapping_counts")
			#23+N; Consecutive_S1_mapping_counts
			# Consecutive S0-based runs should start from line 3 (therefore: NR>=3)
			consecutive_S1_mapping_counts="$(awk -F'\t' 'BEGIN {sum=0} NR>-3 && index($1, "S1") {sum += $9} END {gsub(/\r|\n/, "", sum); print sum}' "$mapping_results_tsv")"
			vals_c_report+=("$consecutive_S1_mapping_counts")
			#24+N; Total_dropped
			total_dropped_counts=$((preprocessing_counts + primary_mapping_counts + consecutive_S0_mapping_counts + consecutive_S1_mapping_counts))
			vals_c_report+=("$total_dropped_counts")
			#25+N; Total_preprocessing_utilities
			vals_c_report+=("${#ref_utility_list[@]}")
			#26+N; Total_states
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==1 {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$assembly_stats_summary_tsv")")
			#27+N; Last_state
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$assembly_stats_summary_tsv")")
			# Total_genome_outputs
			if [[ -f "$genome_outputs_tsv" ]]; then
				total_genome_outputs=$(awk -F'\t' 'BEGIN {count=0} NR>=2 {count += 1} END {gsub(/\r|\n/, "", count); print count}' "$genome_outputs_tsv")
			else
				total_genome_outputs=0
			fi
			vals_c_report+=("$total_genome_outputs")
			#28+N; Total_assemblies
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==3 {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$assembly_stats_summary_tsv")")
			#29+N; Total_genome_assemblies
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==4 {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$assembly_stats_summary_tsv")")
			#30+N; Total_protein_assemblies
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==5 {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$assembly_stats_summary_tsv")")
			#31+N; Last_assembly
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==6 {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$assembly_stats_summary_tsv")")
			#32+N; Last_genome_assembly
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==7 {value = $2; exit} END {gsub(/\r|\n/, "", value); print value}' "$assembly_stats_summary_tsv")")
			#33+N; S0_derivative_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $8; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#34+N; S0_query_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $9; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#35+N; S0_classified_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $10; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#36+N; S0_explained_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $11; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#37+N; S0_incorporated_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $12; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#38+N; S0_unincorporated_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $13; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#39+N; S0_failed_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $14; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#40+N; S0_unclassified_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $15; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#41+N; S0_unexplained_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $16; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#42+N; S0_classified_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $17; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#43+N; S0_explained_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $18; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#44+N; S0_incorporated_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $19; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#45+N; S0_unincorporated_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $20; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#46+N; S0_failed_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $21; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#47+N; S0_unclassified_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $22; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#48+N; S0_unexplained_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $23; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#49+N; S0_total_hits
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $24; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#50+N; S0_mean_hits
			vals_c_report+=("$(awk -F'\t' 'BEGIN {value="None"} NR==2 {value = $25; exit} END {gsub(/\r|\n/, "", value); print value}' "$assemblies_cumulative_tsv")")
			#51+N; S0_contigs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 && index($2, "S0") {sum += $32} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_tsv")")
			#52+N; Total_derivative_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $8} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#53+N; Total_query_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $9} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#54+N; Total_classified_seqs
			total_classified_seqs="$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $10} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")"
			vals_c_report+=("$total_classified_seqs")
			#55+N; Total_explained_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $11} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#56+N; Total_incorporated_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $12} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#57+N; Total_unincorporated_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $13} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#58+N; Total_failed_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $14} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#59+N; Total_unclassified_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $15} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#60+N; Total_unexplained_seqs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $16} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#61+N; Total_classified_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $17} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#62+N; Total_explained_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $18} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#63+N; Total_incorporated_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $19} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#64+N; Total_unincorporated_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $20} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#65+N; Total_failed_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $21} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#66+N; Total_unclassified_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $22} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#67+N; Total_unexplained_reads
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $23} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")")
			#68+N; Total_hits
			total_hits="$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $24} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_cumulative_tsv")"
			vals_c_report+=("$total_hits")
			#69+N; Total_mean_hits
			# Total_mean_hits = Total hits (Column 58) / Total_classified_seqs (Column 44)
			# If there are no classified sequences, the total mean hits will be 0 (to prevent division by zero.)
			if [[ "$total_classified_seqs" -gt 0 ]]; then
				total_mean_hits=$((total_hits / total_classified_seqs))
			else
				total_mean_hits=0
			fi
			vals_c_report+=("$total_mean_hits")
			#70+N; Total_contigs
			vals_c_report+=("$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $32} END {gsub(/\r|\n/, "", sum); print sum}' "$assemblies_tsv")")
			#71+N; Last_assembly_derivative_seqs
			vals_c_report+=("$(awk -F'\t' '{last = $10} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#72+N; Last_assembly_query_seqs
			vals_c_report+=("$(awk -F'\t' '{last = $11} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#73+N; Last_assembly_classified_seqs
			vals_c_report+=("$(awk -F'\t' '{last = $12} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#74+N; Last_assembly_explained_seqs
			vals_c_report+=("$(awk -F'\t' '{last = $13} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#75+N; Last_assembly_incorporated_seqs
			vals_c_report+=("$(awk -F'\t' '{last = $14} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#76+N; Last_assembly_unincorporated_seqs
			vals_c_report+=("$(awk -F'\t' '{last = $15} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#77+N; Last_assembly_failed_seqs
			vals_c_report+=("$(awk -F'\t' '{last = $16} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#78+N; Last_assembly_unclassified_seqs
			vals_c_report+=("$(awk -F'\t' '{last = $17} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#79+N; Last_assembly_unexplained_seqs
			vals_c_report+=("$(awk -F'\t' '{last = $18} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#80+N; Last_assembly_classified_reads
			vals_c_report+=("$(awk -F'\t' '{last = $19} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#81+N; Last_assembly_explained_reads
			vals_c_report+=("$(awk -F'\t' '{last = $20} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#82+N; Last_assembly_incorporated_reads
			vals_c_report+=("$(awk -F'\t' '{last = $21} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#83+N; Last_assembly_unincorporated_reads
			vals_c_report+=("$(awk -F'\t' '{last = $22} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#84+N; Last_assembly_failed_reads
			vals_c_report+=("$(awk -F'\t' '{last = $23} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#85+N; Last_assembly_unclassified_reads
			vals_c_report+=("$(awk -F'\t' '{last = $24} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#86+N; Last_assembly_unexplained_reads
			vals_c_report+=("$(awk -F'\t' '{last = $25} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#87+N; Last_assembly_hits
			vals_c_report+=("$(awk -F'\t' '{last = $29} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#88+N; Last_assembly_mean_hits
			vals_c_report+=("$(awk -F'\t' '{last = $30} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")
			#89+N; Last_assembly_contigs
			vals_c_report+=("$(awk -F'\t' '{last = $32} END {gsub(/\r|\n/, "", last); print last}' "$assemblies_tsv")")

			# echo "DEBUGGING ${#vals_c_report[@]} VALUES: ${vals_c_report[@]}"

			tab_separated_vals_c_report=$(IFS=$'\t'; echo "${vals_c_report[*]}")
			echo -e "$tab_separated_vals_c_report" >> "$consensus_report_tsv"
			# printf "%s\t" "${vals_c_report[@]}" | sed 's/\t$/\n/' >> "$consensus_report_tsv"

			if [[ "${#cols_c_report[@]}" -ne "${#vals_c_report[@]}" ]]; then
				samples_failed_consensus_report+=("Sample '$sample' [${count_sample_report}] contains ${#vals_c_report[@]} columns")
				echo "Error >> The row of sample '$sample' (${count_sample_report}/${#samples_dir_list[@]}) contains ${#vals_c_report[@]} cells (while CURATE expected ${#cols_c_report[@]} columns/cell)"
			fi
			
			# ### OLD VERSION:
			# c1=$(basename "$sample_dir")
			# c2=$(awk -F'\t' 'NR==8 {print $2}' "$sample_report_tsv")
			# c3=$(awk -F'\t' 'NR==2 {print $13}' "$mapping_results_tsv")
			# c_dropped_preprocessing=$(awk -F'\t' 'BEGIN {sum=0} NR>=2 {sum += $5} END {print sum}' "$preprocessing_tsv")
			# c_dropped_mapping=$(awk -F'\t' 'NR==2 {print $9}' "$mapping_results_tsv")

			# utility_list_values=()
			# consensus_assembly_list_values=()

			# ## Retrieve the utility values (on Column 4) from "Preprocessing.tsv"
			# ## based on a matching cell value in Utility (Column 2) (restricting second or higher rows)
			# for utility in "${ref_utility_list[@]}"; do
			# 	c_val=$(awk -F'\t' -v utility="$utility" 'BEGIN {value="None"} NR>=2 && $2 == utility {value = $4; exit} END {print value}' "$preprocessing_tsv")
			# 	utility_list_values+=("$c_val")
			# done

			# ## Retrieve the unmapped read count values (on Column 13) from "mapping_results.tsv"
			# ## based on a matching cell value in Utility (Column 1) (restricting second or higher rows)
			# for assembly in "${consensus_assembly_list[@]}"; do
			# 	if [[ "$assembly" != "S0_G0" ]]; then
			# 		c_val=$(awk -F'\t' -v assembly="$assembly" 'BEGIN {value="None"} NR>=2 && $1 == assembly {value = $13; exit} END {print value}' "$mapping_results_tsv")
			# 		consensus_assembly_list_values+=("$c_val")
			# 		if [[ "$c_val" != "None" ]]; then
			# 			c_dropped_mapping=$((c3 - c_val))
			# 		fi
			# 	fi
			# done

			# c_total_dropped=$((c_dropped_preprocessing + c_dropped_mapping))

			# c_unmapped_suspected_unknown=$(awk -F'\t' 'BEGIN {value="None"} NR>=2 && $2 == "Unmapped_suspected_Unknown.fastq" {value = $3; exit} END {print value}' "$fastq_outputs_tsv")

			# tab_separated_utility_list_values=$(IFS=$'\t'; echo "${utility_list_values[*]}")
			# tab_separated_consensus_assembly_list_values=$(IFS=$'\t'; echo "${consensus_assembly_list_values[*]}")

			# echo -e "$c1\t$c2\t$c3\t$tab_separated_utility_list_values\t$c_unmapped_suspected_unknown\t$tab_separated_consensus_assembly_list_values\t$c_dropped_preprocessing\t$c_dropped_mapping\t$c_total_dropped" >> "$consensus_preprocessing_mapping_tsv"
		done

		if [[ "${#samples_failed_consensus_report[@]}" -eq 0 ]]; then
			echo "* Success! 'Consensus_report.tsv' is ready, containing data from ${#samples_dir_list[@]} sample(s) [${#samples_dir_list[@]} rows X ${#cols_c_report[@]} columns]"
		else
			echo "* Error! 'Consensus_report.tsv' was created, but the data from ${#samples_failed_consensus_report[@]} sample(s) is not properly aligned with the columns."
			echo "  CURATE has expected a table with ${#cols_c_report[@]} columns, but these samples may have a different number of columns per row."
			echo "  This may result in some data being lost/added unexpectedly. Please investigate the rows that contain the following samples:"
			for sample in "${samples_failed_consensus_report[@]}"; do
				echo "  - ${sample}"
			done
		fi

	else
		echo "  ^^ CURATE will skip generating 'Consensus_report.tsv' for now."
		echo "     Please make sure that:"
		echo "     - All Preprocessing utilities (and their order) *fully match* across all samples."
		echo "     - All samples have at least one STAR run - Primary STAR run."

	fi

	### Execute 'Unmapped Final Overrepresented Sequences Extraction' analysis

	# Basic variables
	ufa_output_dir="${consensus_output_dir}/UnmappedFinal_Analysis"
	fastqc_outputs_dir="${ufa_output_dir}/FastQC_reports"
	consensus_rep_records_tsv="/lcrb/Ilya/CURATE_Runs/consensus_outputs_405_samples_03_11_2026/Consensus_rep_records.tsv"

	tsv_output="${ufa_output_dir}/ORS_UnmappedFinal_data.tsv"
	fasta_output="${ufa_output_dir}/ORS_UnmappedFinal_seqs.fasta"
	summary_tsv_output="${ufa_output_dir}/ORS_UnmappedFinal_summary.tsv"
	dist_tsv_output="${ufa_output_dir}/ORS_UnmappedFinal_distribution.tsv"

	mkdir -p "$fastqc_outputs_dir" "$ufa_output_dir"

	unset samples_to_last_assemblies_dict
	unset samples_to_fastqc_prefix_dict
	declare -A samples_to_last_assemblies_dict
	declare -A samples_to_fastqc_prefix_dict

	# Reset the output files
	> "$summary_tsv_output"
	> "$fasta_output"
	echo -e "Sequence_ID\tSample_ID\tOrigin_sample\tOverrep_seq\tLast_assembly\tFrequency\tSeq_length\tTraces_count\tTraced_Consensus_IDs" > "$tsv_output"
	echo -e "Sample_ID\tOrigin_sample\tOverrep_seq_count" > "$dist_tsv_output"

	for sample_dir in "${samples_dir_list[@]}"; do
		sample=$(basename "$sample_dir")
		# Check what is the last Unmapped Final FASTQ file for the current sample
		# It can be either Unmapped_suspected_Unknown or Unmaped.final based on other assembly (past S0_G0) 
		if [[ -f "$sample_dir/outputs/Unmapped.final_S0_G0.fastq" ]]; then
			fastq_output="$sample_dir/outputs/Unmapped_suspected_Unknown.fastq"
		else
			fastq_output=$(echo "$sample_dir/outputs/Unmapped.final"*)
		fi

		# Extract the basename prefix without the FASTQ file extension
		prefix_of_fastqc_output=$(basename "${fastq_output%.*}")
			
		# If the last iteration is:
		# S0_G0  --> The final unmapped file is "Unmapped_suspected_Unknown.fastq"
		# S0_G1+ --> The final unmapped file is "Unmapped.final_[last_assembly].fastq"
		if [[ "$prefix_of_fastqc_output" == "Unmapped_suspected_Unknown" ]]; then
			last_assembly="S0_G0"
		else
			last_assembly="${prefix_of_fastqc_output#*_}"
		fi

		samples_list+=("$sample")
		((ID_count++))

		samples_to_fastqc_prefix_dict["$sample"]="$prefix_of_fastqc_output"
		samples_to_last_assemblies_dict["$sample"]="$last_assembly"

		# - Run FastQC on the unmapped final FASTQ
		# - Rename the FastQC output by the sample name - to make it traceable
		# - Remove the HTML report, since it's redundant (it exists in the zipped file anyway)
		echo "  * Running FastQC on '$(basename "$fastq_output")' for sample '$sample'... (ID: ${ID_count})"
		fastqc -q -o "$fastqc_outputs_dir" "$fastq_output" # Runs FastQC silently (by using '-q' flag)
		mv "$fastqc_outputs_dir/${prefix_of_fastqc_output}_fastqc.zip" "$fastqc_outputs_dir/${sample}_fastqc.zip" 
		rm -f "$fastqc_outputs_dir/${prefix_of_fastqc_output}_fastqc.html"
	done

	echo ""
	echo "* Successfully ran FastQC on ${#samples_list[@]} samples!"

	sleep 1

	## Extract the FastQC ZIP files to directories
	echo "* Extracting ${#samples_list[@]} FastQC ZIP files to directories..."

	for sample in "${samples_list[@]}"; do
		fastqc_output_zip="${fastqc_outputs_dir}/${sample}_fastqc.zip"
		traced_fastqc_output_prefix="${samples_to_fastqc_prefix_dict["$sample"]}_fastqc"

		# - Unzip the FastQC output ZIP to a folder, so that it will allow us to extract "fastqc_data.txt"
		#   and retrieve the overrepresented sequences from there.
		# - Because FastQC unzips to a folder named after the original FASTQ file, we keep a track of the name
		#   changes, using a dictionary, so that we could associate each FASTQ file to a specific sample
		# - We also use "-q" (as a first parameter) to silence unzipping messages, since they are not so informative.
		#   NOTE: Unzip expects the option flags (including '-q') to come before the target zip file name!
		unzip -q "$fastqc_output_zip" -d "$fastqc_outputs_dir"
		mv "${fastqc_outputs_dir}/${traced_fastqc_output_prefix}" "${fastqc_outputs_dir}/${sample}_fastqc"
	done

	echo "* Done! Proceeding to extract the overrepresented sequences..."

	sleep 1

	seq_count=0
	contributing_samples=0
	sample_ID=0
	seq_ID=0

	## Extract the overrepresented sequences from the "fastqc_data.txt" - from each sample.
	for sample in "${samples_list[@]}"; do
		seqs_per_sample=0
		last_assembly=${samples_to_last_assemblies_dict["$sample"]}
		fastqc_output_txt="$fastqc_outputs_dir/${sample}_fastqc/fastqc_data.txt"
		traced_fastqc_output_prefix="${samples_to_fastqc_prefix_dict["$sample"]}"
		((sample_ID++))
		while read -r line; do
		    # Extract sequence (assuming it's the first field)
		    seq=$(echo "$line" | cut -f1)
		    freq=$(echo "$line" | cut -f2)

		    # Debugging: Check if sequence is extracted correctly
		    if [[ -z "$seq" ]]; then
		        echo "Error >> Sequence '${seq}' couldn't be read/extracted correctly from the 'fastqc_data.txt'."
		        echo "         Please try checking that the file is not corrupted and that the FastQC format remains unchanged. Then try running again."
		    ### Check for overrepresented sequence duplicates - If the record exists, skip it!
		    else
		    	((seqs_per_sample++))
		    	((seq_ID++))

		    	# Find traces of the overrepresented sequences in all collected (existing) Consensus sequences
		    	# in "consensus_rep_records.tsv":
		    	# - Traces are detected by index($4, seq), which searches for the exact substring of "seq",
		    	#   and retrieves the starting position - if it does retrieve, then it evaluates to true.
		    	#   In other words, it checks that the query sequence is contained by Column 4
				mapfile -t matching_consensus_IDs < <(
				    awk -F'\t' -v seq="$seq" 'NR>1 && index($4, seq) {print $1}' "$consensus_rep_records_tsv"
				)

				# Save the consensus IDs as a string, with the IDs separated by commas
				if [[ "${#matching_consensus_IDs[@]}" -gt 0 ]]; then
					printf -v comma_separated_val '%s, ' "${matching_consensus_IDs[@]}"
					string_sep_matching_consensus_IDs="${comma_separated_val%, }"
					# comma_separated_matching_consensus_IDs=$(IFS=,; echo "${matching_consensus_IDs[*]}")
				else
					string_sep_matching_consensus_IDs="-"
				fi

				# Write to outputs:
		    	echo -e "${seq_ID}\t${sample_ID}\t${sample}\t${seq}\t${last_assembly}\t${freq}\t${#seq}\t${#matching_consensus_IDs[@]}\t${string_sep_matching_consensus_IDs}" >> "$tsv_output"
			    echo -e ">${seq_ID}|${sample}\n${seq}" >> "$fasta_output"

		    fi
		done < <(awk "/>>Overrepresented sequences/,/>>END_MODULE/" "$fastqc_output_txt" | tail -n +2 | head -n -1 | grep -v "^#")

		if [[ "$seqs_per_sample" -gt 0 ]]; then
			((contributing_samples++))
			echo "  * Extracted ${seqs_per_sample} sequence(s) from '$sample' [traced to '${traced_fastqc_output_prefix}.fastq'] (Progress: $sample_ID/${#samples_list[@]} samples)"
		else
			echo "  * Skipping '$sample' [traced to '${traced_fastqc_output_prefix}.fastq'] because it contains no overrepresented sequences..."
		fi

		seq_count=$((seq_count + seqs_per_sample))
		echo -e "${sample_ID}\t${sample}\t${seqs_per_sample}" >> "$dist_tsv_output"
	done

	echo ">> Done!"
	echo ""

	# Create the summary TSV report
	echo -e "---- Unmapped Final Overrepresented Sequences Extraction Summary ----" >> "$summary_tsv_output"
	echo -e "Job_status\tSuccess" >> "$summary_tsv_output"
	echo -e "Scanned_samples\t${#samples_list[@]}" >> "$summary_tsv_output"
	echo -e "Contributing_samples\t${contributing_samples}" >> "$summary_tsv_output"
	echo -e "Overrep_seqs\t${seq_count}" >> "$summary_tsv_output"

	echo ""
	echo "---- Unmapped Final Overrepresented Sequences Extraction Summary ----"
	echo ""
	echo "Scanned samples:      ${#samples_list[@]}"
	echo "Contributing samples: ${contributing_samples}"
	echo "Overrep. seqs:        ${seq_count}"
	echo ""
	echo "Key:"
	echo " * Scanned samples is the total count of valid samples that were processed with FastQC."
	echo "   These samples were inspected for final outputs and contain an unmapped final FASTQ file:"
	echo "     -> 'Unmapped.final_[assembly].fastq' if CURATE performed at least 2 iterations."
	echo "     -> 'Unmapped_suspected_Unknown.fastq' if CURATE performed a single iteration only (S0_G0, Primary STAR)"
	echo " * Contributing samples is the total count of valid samples that were both processed with FastQC"
	echo "   and had contributed at least one overrepresented sequences to the outputs."
	echo " * Overrep. seqs. is the total count of extracted overrepresented sequences from all contributing samples."
	echo ""
	echo "---------------------------------------------------------------------"

	### Wrap up the CURATE Consensus Job 

	# Count the number of errors in the logs file
	# * Pattern is: Error / ERROR / "error " (trailing space is included in order to exclude "error.png" from the FastQC)
	# * If a line contains more than one matching pattern (e.g., "ERROR: Job has an Error ..."); 
	#   grep -c will only count that line once.
	error_count=$(grep -Ec "Error|ERROR|error " "$path_to_log_file")

	echo ""
	echo ">>>>>    Success! CURATE's Consensus Processing job is complete!    <<<<<"
	echo " The job has finished with ${error_count} error(s)"
	echo ""
	Job_Stopwatch "Job" "End"

	job_metadata_tsv="$consensus_output_dir/job_metadata.tsv"

	echo -e "========= CURATE's Consensus Job Metadata (job_metadata.tsv) =========" > "$job_metadata_tsv"
	echo -e "" >> "$job_metadata_tsv"
	echo -e "------- Sample Job Information -------" >> "$job_metadata_tsv"
	echo -e "Job_duration_longformat\t${duration}" >> "$job_metadata_tsv"
	echo -e "Job_duration_sec\t${elapsed_sec}" >> "$job_metadata_tsv"
	echo -e "Job_start\t${start_time}" >> "$job_metadata_tsv"
	echo -e "Job_end\t${end_time}" >> "$job_metadata_tsv"
	echo -e "Peak_RAM_KB\t-" >> "$job_metadata_tsv"
	echo -e "Peak_RAM_GB\t-" >> "$job_metadata_tsv"
	echo -e "Errors_count\t${error_count}" >> "$job_metadata_tsv"
	echo -e "" >> "$job_metadata_tsv"
	echo -e "------- Passed Job Parameters (User-input, defaults, and processes) -------" >> "$job_metadata_tsv"
	echo -e "" >> "$job_metadata_tsv"
	echo -e "****** Required parameters ******" >> "$job_metadata_tsv"
	echo -e "ID\tDescription\tInput_parameter\tInput_value" >> "$job_metadata_tsv"
	echo -e "1\tInput_dir\ti\t${consensus_input_dir}" >> "$job_metadata_tsv"
	echo -e "2\tOutput_dir\tf\t${consensus_output_dir}" >> "$job_metadata_tsv"
	echo -e "" >> "$job_metadata_tsv"
	echo -e "------- Inputs validation -------" >> "$job_metadata_tsv"
	echo -e "Total_detected_samples\t${#dir_list[@]}" >> "$job_metadata_tsv"
	echo -e "Total_valid_samples\t${#samples_dir_list[@]}" >> "$job_metadata_tsv"
	echo -e "" >> "$job_metadata_tsv"
	echo -e "------- End of job metadata parameters -------" >> "$job_metadata_tsv"

}

# Base variables:

# Run the functions:
# The order matters!!
Startup
Get_UserInputs "$@"

## Save cumulative metadata for the accessions 
## (to be used across multiple FASTQ samples)
unset acc_to_organisms
declare -A acc_to_organisms

# Iterate over each FASTQ sample input:
for i in "${!fastq_inputs[@]}"; do

	sample_fastq="${fastq_inputs[$i]}"
	sample="${sample_fastq%%.*}"
	sample_count=$((i + 1))

	next_instructions="Next_Genome"

	# Generate the sample output's directory and its outputs sub-directory
	mkdir -p "${sample_root_path}/${sample}/outputs"

	# Reset the sample-specific assembly stats:
	state=0 
	genome_version=0
	assemblies_list=()
	utility_list=()
	
	sample_original_total_fastq_reads="${original_total_fastq_reads["$sample_fastq"]}"
    most_freq_read_len=$(awk 'NR % 4 == 2 {print length($1)}' "$set_original_fastqs_path/$sample_fastq" | sort | uniq -c | sort -nr | head -1 | awk '{print $2}')
    counts_most_freq_read_len=$(awk 'NR % 4 == 2 {print length($1)}' "$set_original_fastqs_path/$sample_fastq" | sort | uniq -c | sort -nr | head -1 | awk '{print $1}')
    percentage_of_most_freq_read_len=$(( 100 * counts_most_freq_read_len / sample_original_total_fastq_reads ))

	unset preprocess_stats
	unset preprocess_filters
	unset all_rep_overrep_seqs
	unset all_der_overrep_records
	unset mapping_results
	unset assembly_stats
	declare -A -g preprocess_stats
	declare -A -g preprocess_filters
	declare -A -g all_rep_overrep_seqs
	declare -A -g all_der_overrep_records
	declare -A -g mapping_results
	declare -A -g assembly_stats

    unset cum_derivative_seqs_S
    unset cum_query_seqs_S
    unset cum_classified_rep_seqs_S
    unset cum_explained_rep_seqs_S
    unset cum_incorp_rep_seqs_S
    unset cum_unincorp_rep_seqs_S
    unset cum_failed_rep_seqs_S
    unset cum_unclassified_rep_seqs_S
    unset cum_unexplained_rep_seqs_S

	unset cum_classified_reads_S
	unset cum_explained_reads_S
	unset cum_incorp_reads_S
	unset cum_unincorp_reads_S
	unset cum_failed_reads_S
	unset cum_unclassified_reads_S
	unset cum_unexplained_reads_S

    unset cum_total_hits_S
    unset cum_mean_hits_S
    
    declare -A -g cum_derivative_seqs_S
	declare -A -g cum_query_seqs_S
	declare -A -g cum_classified_rep_seqs_S
	declare -A -g cum_explained_rep_seqs_S
	declare -A -g cum_incorp_rep_seqs_S
	declare -A -g cum_unincorp_rep_seqs_S
	declare -A -g cum_failed_rep_seqs_S
	declare -A -g cum_unclassified_rep_seqs_S
	declare -A -g cum_unexplained_rep_seqs_S

	declare -A -g cum_classified_reads_S
	declare -A -g cum_explained_reads_S
	declare -A -g cum_incorp_reads_S
	declare -A -g cum_unincorp_reads_S
	declare -A -g cum_failed_reads_S
	declare -A -g cum_unclassified_reads_S
	declare -A -g cum_unexplained_reads_S

	declare -A -g cum_total_hits_S
	declare -A -g cum_mean_hits_S

	LOCK_SampleProcessing=false

    # Announce that a new FASTq sample is being analyzed

    echo ""
    echo "============= Starting to process a new FASTQ sample ============="
    echo "Current sample: ${sample_fastq}"
    echo "Progress: Sample #$((i + 1)) (Processed ${i}/${#fastq_inputs[@]} samples)"
    echo "Total reads: ${sample_original_total_fastq_reads}"
    echo ""
    echo "Most frequent read length: ${most_freq_read_len} bp"
    echo "  ^^ This is the most represented read length, appearing in ${counts_most_freq_read_len}/${sample_original_total_fastq_reads} (${percentage_of_most_freq_read_len}%) total reads"
    echo "     Therefore, STAR will use the parameter 'sjdbOverhang=$((most_freq_read_len - 1))' for genome indexing."
    echo ""
    echo "Main reference [origin]: ${state_organism_references[0]} (TaxID: ${state_taxid_references[0]})"
    echo "=================================================================="
    echo ""

	# Start the stopwatch to record the duration of processing per sample
	Job_Stopwatch "Sample - '${sample_fastq}'" "Start"

	while [[ "$state" -le "$final_state" ]]; do
		
		# CD to the current sample directory (and repeat that for every genome and state)
		# This ensures that every assembly has its output directory
		cd "${sample_root_path}/${sample}"

		### EXTRACTION OF PARAMETERS ###

		### Extract the BLAST command and its organism query parameters (per State)
		input_cmd="${blast_commands_dict["$state"]}"
		taxid_reference="${state_taxid_references["$state"]}"
		organism_reference="${state_organism_references["$state"]}"
		organism_reference_underscore="${state_organism_references_underscore["$state"]}"
		
		### Extract the BLAST database (for search, per State)
		blast_db=$(echo "$input_cmd" | grep -oP '(?<=-db )\S+')

		read -ra conv_cmd_array <<< "$input_cmd" 
		blast_type="${conv_cmd_array[0]}" #This command extracts the first part of the command, revealing the type of BLAST
		blast_type="${blast_type/blast/BLAST}"
		
		# Adjust the assembly-type based on the BLAST command
		if [[ "$blast_type" == "BLASTn" || "$blast_type" == "tBLASTx" ]]; then
			assembly_ID="S${state}_G${genome_version}"
			sub_dirs_to_create=("${assembly_ID}/Unmapped_seqs" "${assembly_ID}/Genome" "${assembly_ID}/STAR_Align" "${assembly_ID}/fastQC" "${assembly_ID}/raw_data")
		elif [[ "$blast_type" == "BLASTx" ]]; then
			assembly_ID="S${state}"
			sub_dirs_to_create=("${assembly_ID}/Unmapped_seqs")
		fi
		
		# Create the sub-directories that are specific for the given assembly
		mkdir -p "${sub_dirs_to_create[@]}"

	    ### Extract the classification attempts:
		IFS=',' read -r -a A_input <<< "$attempt_filters_per_state"
		for i_2 in "${!A_input[@]}"; do
	    	if [[ "$i_2" == "$state" ]]; then
	        	A_val="${A_input[$i_2]}"
		    	IFS=':' read -r -a A_subvalue <<< "$A_val"
				IFS='-' read -r -a min_identity_relaxed_filter <<< "${A_subvalue[0]}"
				IFS='-' read -r -a min_query_coverage_relaxed_filter <<< "${A_subvalue[1]}"
			fi
		done

		### CALLING FUNCTIONS ###

		if [[ "$state" -eq 0 && "$genome_version" -eq 0 && "$assembly_ID" == *"G"* ]]; then
			acc_seq_list_per_state=("${original_acc_seq_list[@]}")
		elif [[ "$state" -gt 0 && "$genome_version" -eq 0 && "$assembly_ID" == *"G"* ]]; then
			acc_seq_list_per_state=()
		fi

	    # Announce what's coming up:
	    if [[ "$next_instructions" == "Next_Genome" || "$next_instructions" == "Next_State" ]]; then
	    	echo ""
	    	echo ">>>> CURATE ASSEMBLY CHECKPOINT: Switching to '${assembly_ID}' <<<<"
	    	echo ""
	    fi

    	# Call the STAR Genome Indexing and Alignment function
    	# To activate the function, it needs to make sure that:
    	# - The assembly is genome-based
    	# - CURATE has given a proper instruction to align the genome (by signaling "Next_Genome")
    	STAR_run_status=false
    	if [[ "$assembly_ID" == *"G"* && "$next_instructions" == "Next_Genome" ]]; then
    		STAR_GenomeIndex_And_Align
    		STAR_run_status=true
    	fi

    	sleep 1

    	# Call the Attribution and Expansion function
    	Classification_And_GenomeExpansion

	    ### Master Regulator of Genome versions and States:

	    ### In State 0, after successfully reconstructing the genome - add it to the iterable genome list:
	    # If the pipeline is instructed to move on to the next genome (Genome 1)
	    # (to try to detect more overrepresented sequences and attribute them)

		assemblies_list+=("$assembly_ID")
		last_assemblyID="$assembly_ID"
		len_assemblies=${#assemblies_list[@]}
		i_last_assemblyID=$(( len_assemblies - 1 ))

	    if [[ "$STAR_run_status" == "true" ]]; then
		    last_genome_assemblyID="$assembly_ID"
		    i_last_genome_assemblyID=$(( len_assemblies - 1 ))
		# else
		# 	last_genome_assemblyID="-"
		fi

		if [[ "$next_instructions" == "Next_Genome" ]]; then
			genome_version=$((genome_version + 1))
			assembly_ID="S${state}_G${genome_version}"

	    # If the pipeline is instructed to move on to the next state
		elif [[ "$next_instructions" == "Next_State" ]]; then

	        # Move to the next state (and genome, if applicable.)
			state=$((state + 1))
			genome_version=0 #<< Automatically "resets" the genome version to 0
			assembly_ID="S${state}_G${genome_version}"

	    # If the pipeline is instructed to reach the end OR reaches it by itself 
		elif [[ "$next_instructions" == "Finish_State" ]]; then
			genome_based_assemblies_count=0
			protein_based_assemblies_count=0

			for assembly in "${assemblies_list[@]}"; do
				if [[ "$assembly" == *"G"* ]]; then
					((genome_based_assemblies_count++))
				else
					((protein_based_assemblies_count++))
				fi
			done

	    	echo ""
	    	echo ">>>> CURATE ASSEMBLY CHECKPOINT: Iterative Classification is Complete! <<<<"
	    	echo ""
	    	echo "     ----------------------- Assembly Stats Summary -----------------------"
	    	echo "     Current sample:               ${sample_fastq}"
	    	echo "     Last state:                   State #${state}"
	    	echo "     Total assemblies:             ${#assemblies_list[@]}"
			echo "       Genome-based:               ${genome_based_assemblies_count}"
			echo "       Protein-based:              ${protein_based_assemblies_count}"
	    	echo "     Last assembly:                ${last_assemblyID}"
	    	echo "     Last genome-based assembly:   ${last_genome_assemblyID}"
	    	echo ""
	    	echo "     Assemblies in order:"

			for i_2 in "${!assemblies_list[@]}"; do
				echo "       ($((i_2 + 1))) ${assemblies_list[$i_2]}"
			done

			echo "     ----------------------------------------------------------------------"
			break
		fi
	done

	# Call the Sample Preprocessing and Validation function:
	if [[ "$LOCK_SampleProcessing" == false ]]; then
		echo ""
		echo ">>>> Proceeding to Sample Processing <<<<"
		echo ""
		Sample_Processing_And_Validation
	fi

done

# Count the number of errors in the logs file
# * Pattern is: Error / ERROR / "error " (trailing space is included in order to exclude "error.png" from the FastQC)
# * If a line contains more than one matching pattern (e.g., "ERROR: Job has an Error ..."); 
#   grep -c will only count that line once.
error_count=$(grep -Ec "Error|ERROR|error " "$path_to_log_file")

echo ""
echo ">>>>>    Success! CURATE's job is complete!    <<<<<"
echo " The job has finished with ${error_count} error(s)"
echo ""
Job_Stopwatch "Job" "End"

#!/bin/bash

if [ "$#" -lt 4 ]; then
    echo "Usage: $0 <SUBMISSIONS> <TARGETS> <TESTS> <ANSWERS> [options]"
    exit 1
fi    

SUBMISSIONS=$1
TARGETS=$2
TESTS=$3
ANSWERS=$4

# Default values for flags
verbose=false
noexecute=false
nolc=false
nocc=false
nofc=false

# Parse command-line arguments manually
for arg in "$@"; do
    case "$arg" in
        -v) verbose=true ;;
        -noexecute) noexecute=true ;;
        -nolc) nolc=true ;;
        -nocc) nocc=true ;;
        -nofc) nofc=true ;;
        #*) echo "Invalid option: $arg"; exit 1 ;;
    esac
done




#cd Shell-Scripting-Assignment-Files


find_file() {
    if [ -d "$1" ]; then
        for i in "$1"/*; do
            find_file "$i" 
        done
    elif [ -f "$1" ] && [[ "$1" =~ \.c$|\.cpp$|\.java$|\.py$ ]]; then
        echo "$1" 
    fi    
}

initializeCSV()
{
    if $nolc; then
       echo "student_id,student_name,language,matched,not_matched,comment_count,function_count" >  "$TARGETS"/results.csv
    elif $nocc; then
       echo "student_id,student_name,language,matched,not_matched,line_count,function_count" >  "$TARGETS"/results.csv
    elif $nofc; then
       echo "student_id,student_name,language,matched,not_matched,line_count,comment_count" >  "$TARGETS"/results.csv   
    elif $noexecute; then
       echo "student_id,student_name,language,line_count,comment_count,function_count" >  "$TARGETS"/results.csv   
    else
       echo "student_id,student_name,language,matched,not_matched,line_count,comment_count,function_count" >  "$TARGETS"/results.csv 
    fi        
       
}

lineCount()
{
    for file in "$1"; do
      if [[ -f "$file" && "$file" =~ \.(cpp|java|c|py)$ ]]; then
        lines=$(wc -l < "$1" | xargs) #xargs used to remove trailing spaces so not sure why space comes
      fi
    done

    echo "$lines"
}

commentCount()
{
    for file in "$1"; do
      if [[ -f "$file" && "$file" =~ \.(cpp|java|c|py)$ ]]; then
        if [[ "$file" == *.py ]]; then
        comments=$(grep -c "#" "$1")
        else
        comments=$(grep -c "//" "$1")
        fi
      fi
    done

    echo "$comments"

}

functionCount() {
    file="$1"
    
    
    if [[ "$file" == *.cpp ]] || [[ "$file" == *.c ]]; then

        functions=$(grep -E '^[[:space:]]*[a-zA-Z_][a-zA-Z0-9_<>]*[[:space:]]+[a-zA-Z_][a-zA-Z0-9_]*[[:space:]]*\([^)]*\)[[:space:]]*\{' "$file" | wc -l)
    elif [[ "$file" == *.java ]]; then

        functions=$(grep -E '^[[:space:]]*(public|private|protected)?[[:space:]]*(static)?[[:space:]]*[a-zA-Z_][a-zA-Z0-9_]*[[:space:]]+[a-zA-Z_][a-zA-Z0-9_]*[[:space:]]*\(.*\)[[:space:]]*\{' "$file" | wc -l)
    
    elif [[ "$file" == *.py ]]; then
      
        functions=$(grep -c '^[[:space:]]*def[[:space:]]\+[a-zA-Z_][a-zA-Z0-9_]*[[:space:]]*(.*):' "$file")
    fi

    echo "$functions"
}



# lineAndCommentCount() {
    
#     for file in "$1"; do
#       if [[ -f "$file" && "$file" =~ \.(cpp|java|c|py)$ ]]; then
#         lines=$(wc -l < "$1" | xargs) #xargs used to remove trailing spaces so not sure why space comes
#         if [[ "$file" == *.py ]]; then
#         comments=$(grep -c "#" "$1")
#         else
#         comments=$(grep -c "//" "$1")
#         fi
#       fi
#     done

#     echo "$lines $comments"
# }

compileAndMatch() {
    file="$1"
    outputDir=$(dirname "$file")

    if [[ "$file" == *.c || "$file" == *.cpp ]]; then
        if [[ "$file" == *.cpp ]]; then
            gppOrGcc="g++"
        else
            gppOrGcc="gcc"  # Use gcc for C files
        fi
        
        $gppOrGcc "$file" -o "$outputDir/main.out"

        i=1
        for test in "$TESTS"/test*.txt; do
            "$outputDir/main.out" < "$test" > "${outputDir}/out${i}.txt"
            ((i++))
        done

    elif [[ "$file" == *.py ]]; then
        i=1
        for test in "$TESTS"/test*.txt; do
            python3 "$file" < "$test" > "${outputDir}/out${i}.txt"
            ((i++))
        done

    elif [[ "$file" == *.java ]]; then
        BASE_DIR=$(pwd)
        FULL_TESTS="$BASE_DIR/$TESTS"

        cd "$outputDir"
        fileName=$(basename "$file") 
        javac "$fileName"                         
        className="${fileName%.java}" 
                 
        i=1
        for test in "$FULL_TESTS"/test*.txt; do
            #java "$className" < "$test" > "out${i}.txt"
            java "$className" < "$test" > "out${i}.txt"

            ((i++))
        done

        cd - > /dev/null
    fi


    totalMatch=0
    totalMismatch=0

    # Comparing output with answers
    for ans in "$ANSWERS"/ans*.txt; do
       fileName=$(basename "$ans")
       number=${fileName#ans}
       number=${number%.txt}
       outputFile="${outputDir}/out${number}.txt"
    
       if diff -q "$ans" "$outputFile" > /dev/null; then
        totalMatch=$((totalMatch + 1))
       else
        totalMismatch=$((totalMismatch + 1))
       fi
    done


    echo -n "$totalMatch," >> "$TARGETS/results.csv" 
    echo -n "$totalMismatch," >> "$TARGETS/results.csv"
}



organize() {
    #mkdir -p "$TARGETS"/{C,C++,Java,Python}
    rm -rf "$TARGETS" && mkdir -p "$TARGETS"/{C,C++,Java,Python}

    initializeCSV 

    for zipped in "$SUBMISSIONS"/*.zip; do

        id=${zipped:(-11):7}
        echo -n "$id," >>  "$TARGETS/results.csv"

        baseFile=$(basename "$zipped")   # Step 1: get filename
        name=${baseFile%%_*}
        echo -n "\"$name\"," >>  "$TARGETS/results.csv"

        if $verbose; then
           echo "Organizing Files of $id"
        fi   

        unzip -q "$zipped" -d temporary  

        codeFile=$(find_file temporary)

       
        if [[ "$codeFile" == *.c ]]; then
            mkdir -p "$TARGETS/C/$id"
            mv "$codeFile" "$TARGETS/C/$id/main.c"
            echo -n "C," >> "$TARGETS/results.csv"
        elif [[ "$codeFile" == *.cpp ]]; then
            mkdir -p "$TARGETS/C++/$id"
            mv "$codeFile" "$TARGETS/C++/$id/main.cpp"
            echo -n "C++," >> "$TARGETS/results.csv"
        elif [[ "$codeFile" == *.java ]]; then
            mkdir -p "$TARGETS/Java/$id"
            mv "$codeFile" "$TARGETS/Java/$id/Main.java"
            echo -n "Java," >> "$TARGETS/results.csv"
        elif [[ "$codeFile" == *.py ]]; then
            mkdir -p "$TARGETS/Python/$id"
            mv "$codeFile" "$TARGETS/Python/$id/main.py"
            echo -n "Python," >> "$TARGETS/results.csv"
        fi
        
        #delete the temp dir
        rm -rf temporary

         #line and comments count       
        if $nolc; then
           read commentCount < <(commentCount "$TARGETS"/*/"$id"/*)
           read functionCount < <(functionCount "$TARGETS"/*/"$id"/*)
        elif $nocc; then
          read lineCount < <(lineCount "$TARGETS"/*/"$id"/*)
          read functionCount < <(functionCount "$TARGETS"/*/"$id"/*)
        elif $nofc; then
          read commentCount < <(commentCount "$TARGETS"/*/"$id"/*)
          read lineCount < <(lineCount "$TARGETS"/*/"$id"/*) 
        else
          #read lineCount commentCount < <(lineAndCommentCount "$TARGETS"/*/"$id"/*)
          read commentCount < <(commentCount "$TARGETS"/*/"$id"/*)
          read lineCount < <(lineCount "$TARGETS"/*/"$id"/*)
          read functionCount < <(functionCount "$TARGETS"/*/"$id"/*)
        fi

        
        #compile match
        if [ "$noexecute" == false ]; then
           if $verbose; then
              echo "Executing Files of $id"
            fi  
           compileAndMatch "$TARGETS"/*/"$id"/*.*
             
        fi
        
        # update csv
        if $nolc; then
          echo -n "$commentCount," >>  "$TARGETS/results.csv"
          echo  "$functionCount" >>  "$TARGETS/results.csv"
        elif $nocc; then
          echo  -n "$lineCount," >>  "$TARGETS/results.csv"
          echo  "$functionCount" >>  "$TARGETS/results.csv"
        elif $nofc; then
          echo -n "$lineCount," >>  "$TARGETS/results.csv"
          echo  "$commentCount" >>  "$TARGETS/results.csv"
        else
          echo -n "$lineCount," >>  "$TARGETS/results.csv"
          echo -n "$commentCount," >>  "$TARGETS/results.csv"
          echo  "$functionCount" >>  "$TARGETS/results.csv"
          
        fi 

      
        
    done

    if $verbose; then
           echo "All Submissions Processed Successfully"
    fi       
}





# Call organize function to start the process
organize

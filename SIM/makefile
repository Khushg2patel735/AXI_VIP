#==================================
# AXI Layered TB
# KHUSH PATEL
#==================================

TOP = axi_tb_top

VLOG = vlog
VSIM = vsim
VCOVER = vcover
VLIB = vlib
MAKE = make

#FILELIST = filelist.f

#----------------------------------
# Directories
#----------------------------------
LOG_DIR = logs
COV_DIR = cov
REPORT_DIR = reports
TOOLS_DIR = ../TOOLS
#----------------------------------
# Default test (override from cmd)
#----------------------------------
TEST  = axi_sanity_test
TEST1 = axi_sanity_test
TEST2 = axi_strb_test
TEST3 = AXI_SLVERR_TEST
TEST4 = AXI_STROBE_TEST
#----------------------------------
# Coverage
#----------------------------------
MERGE_COV_NAME = axi_cov

#----------------------------------
# Library
#----------------------------------
lib:
	$(VLIB) work


#----------------------------------
# Create Directories
#----------------------------------
dirs:
	mkdir -p $(LOG_DIR)
	mkdir -p $(COV_DIR)
	mkdir -p $(REPORT_DIR)

#----------------------------------
# Compile
#----------------------------------
comp: lib
	#$(VLOG) -sv +acc -f $(FILELIST)
	$(VLOG) -sv +acc -mfcu +incdir+../ENV +incdir+../ENV/AXI_MAS_AGENT +incdir+../ENV/AXI_SLV_AGENT +incdir+../ENV/INF +incdir+../TEST +incdir+../TEST/PKG +incdir+../TEST/SEQS +incdir+../TEST/TESTS +incdir+../TEST/VSEQS ../ENV/INF/axi_mas_inf.sv ../ENV/INF/axi_slv_inf.sv ../TEST/PKG/axi_mas_pkg.sv ../TEST/PKG/axi_slv_pkg.sv ../TEST/PKG/axi_env_pkg.sv ../TEST/PKG/axi_test_pkg.sv ../TOP/axi_tb_top.sv



#cov_comp: lib
#	$(VLOG) -coveropt 3 -cover bcestf +acc ../RTL/axi.sv ../TEST/00_axi_pkg.sv ../TOP/axi_tb_top.sv +incdir+../ENV +incdir+../TEST

cov_comp: lib
	$(VLOG) -sv \
	-cover bcestf \
	+acc \
	../RTL/axi.sv \
	../TEST/00_axi_pkg.sv \
	../TOP/axi_tb_top.sv \
	+incdir+../ENV \
	+incdir+../TEST

#----------------------------------
# Run Single Test (CLI)
#----------------------------------
sim: comp
	$(VSIM) -c -voptargs=+acc -sv_seed random $(TOP) -do "run -all; quit"  +UVM_TESTNAME=$(TEST)	
	#	$(VSIM) -c -voptargs=+acc $(TOP) -do "run -all; quit"

#sim_cov:
#	$(VSIM) -c -voptargs=+acc $(TOP) -do "coverage save -onexit $(TEST).ucdb; run -all; quit"  +$(TEST) -l $(TEST).log

sim_cov:dirs
	$(VSIM) -coverage \
	-c \
	-voptargs=+acc \
	$(TOP) \
	-do "coverage save -onexit $(COV_DIR)/$(TEST).ucdb; run -all; quit" \
	+UVM_TESTNAME=$(TEST) \
	-l $(LOG_DIR)/$(TEST).log

sim_wt:
	$(VSIM) -voptargs=+acc $(TOP) -c -do "run -all; quit" 
#----------------------------------
# Run GUI
#----------------------------------
sim_gui: comp
	#$(VSIM) -voptargs=+acc $(TOP) -do "run -all; quit"
	$(VSIM) -voptargs=+acc -sv_seed random $(TOP) -do "do wave.do; run -all"  +UVM_TESTNAME=$(TEST)


sim_gui_w: comp
	$(VSIM) -voptargs=+acc $(TOP) -do "do wave.do; run -all" +UVM_TESTNAME=$(TEST)

sim_a:
	$(VSIM) -voptargs=+acc $(TOP) -assertdebug -c -do "run -all;exit" +UVM_TESTNAME=$(TEST)

sim_ag:
	$(VSIM) -voptargs=+acc $(TOP) -assertdebug -do "run -all" +UVM_TESTNAME=$(TEST)


sim_vis: comp
	$(VSIM) \
	-visualizer \
	-qwavedb=+signal+class+transaction=uvm+uvm_schematic+assertion+report=class \
	-voptargs="+acc" \
	-assertdebug \
	$(TOP) \
	+UVM_TESTNAME=$(TEST)
	
sim_vis_run: comp
	$(VSIM) \
	-visualizer \
	-qwavedb=+signal+class+transaction=uvm+uvm_schematic+assertion+report=class \
	-voptargs="+acc" \
	-assertdebug \
	$(TOP) \
	+UVM_TESTNAME=$(TEST) \
	-do "run 1ns"
#----------------------------------
# Quick Run
#----------------------------------
run: comp sim

run_g: comp sim_gui

test1:
	$(MAKE) sim TEST=$(TEST1)
test2:
	$(MAKE) sim TEST=$(TEST2)
test3:
	$(MAKE) sim TEST=$(TEST3)
test4:
	$(MAKE) sim TEST=$(TEST4)

test1_a: comp
	$(MAKE) sim_a TEST=$(TEST1)
test2_a: comp
	$(MAKE) sim_a TEST=$(TEST2)
test3_a: comp
	$(MAKE) sim_a TEST=$(TEST3)
test4_a: comp
	$(MAKE) sim_a TEST=$(TEST4)



test1_ag: comp
	$(MAKE) sim_ag TEST=$(TEST1)
test2_ag: comp
	$(MAKE) sim_ag TEST=$(TEST2)
test3_ag: comp
	$(MAKE) sim_ag TEST=$(TEST3)
test4_ag: comp
	$(MAKE) sim_ag TEST=$(TEST4)


test1_g:
		$(MAKE) sim_gui_w TEST=$(TEST1)
test2_g:
		$(MAKE) sim_gui_w TEST=$(TEST2)
test3_g:
		$(MAKE) sim_gui_w TEST=$(TEST3)
test4_g:
		$(MAKE) sim_gui_w TEST=$(TEST4)


regress: comp
	$(MAKE) sim TEST=$(TEST1)
	$(MAKE) sim TEST=$(TEST2)
	$(MAKE) sim TEST=$(TEST3)
	$(MAKE) sim TEST=$(TEST4)

regress_cov: cov_comp
	$(MAKE) sim_cov TEST=$(TEST1)
	$(MAKE) sim_cov TEST=$(TEST2)
	$(MAKE) sim_cov TEST=$(TEST3)
	$(MAKE) sim_cov TEST=$(TEST4)

	$(VCOVER) merge $(COV_DIR)/$(MERGE_COV_NAME).ucdb \
	$(COV_DIR)/$(TEST1).ucdb \
	$(COV_DIR)/$(TEST2).ucdb \
	$(COV_DIR)/$(TEST3).ucdb \
	$(COV_DIR)/$(TEST4).ucdb

	vcover report -html -details \
	-output $(REPORT_DIR) \
	$(COV_DIR)/$(MERGE_COV_NAME).ucdb

	@echo "---------------------------------"
	@echo "Regression Done"
	@echo "Coverage DB : $(COV_DIR)/axi_cov.ucdb"
	@echo "HTML Report : $(REPORT_DIR)/index.html"
	@echo "---------------------------------"

html:
	@echo "---------------------------------"
	@echo "Report Open"
	xdg-open $(REPORT_DIR)/index.html >/dev/null 2>&1 &
	@echo "---------------------------------"

#----------------------------------
# Full Dashboard Flow
#----------------------------------

dashboard: regress_cov

	@echo ""
	@echo "Generating Dashboard..."
	@echo ""

	python3 $(TOOLS_DIR)/regression_dashboard.py

	python3 $(TOOLS_DIR)/coverage_parser.py

	python3 $(TOOLS_DIR)/analytics_generator.py

	python3 $(TOOLS_DIR)/dashboard_generator.py

	@echo ""
	@echo "Dashboard Generated"
	@echo ""
	@echo "../SIM/dashboard/index.html"
	@echo ""

clean:
	@echo "Cleaning old simulation data..."
	rm -rf work
	rm -f *.log
	rm -f *.ucdb
	rm -rf axi_cov
	rm -f transcript
	@echo "Done."

clean_dir:
	@echo "Cleaning old simulation data..."
	rm -rf work
	rm -rf logs
	rm -rf cov
	rm -rf reports
	rm -f transcript
	@echo "Done."


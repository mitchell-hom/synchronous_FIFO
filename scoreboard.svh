class scoreboard extends uvm_scoreboard;
	`uvm_component_utils(scoreboard);

	uvm_analysis_imp #(packet, scoreboard) mAI;
	logic compare;
    logic [global_constants::BUS_WIDTH-1:0] data_compare;
  	logic [global_constants::BUS_WIDTH-1:0] wr_queue[$];
    logic [global_constants::BUS_WIDTH-1:0] rd_queue[$];
    logic wr_ack_queue[$];
    logic wr_err_queue[$];
    logic rd_ack_queue[$];
    logic rd_err_queue[$];
    logic sinit_queue[$];
	
	function new(string name, uvm_component parent);
		super.new(name, parent);
      
		mAI = new("mAI", this);
	endfunction

	// phases
	virtual function void build_phase(uvm_phase phase);
		super.build_phase(phase);
	endfunction : build_phase
       	
	// checking
	virtual function void write(packet pkt);
      	//// HANDSHAKE CHECKING ////
        // need to report a write/read error, even if SINIT was asserted
      	// data out, data count, full, empty should be checked depending on
      	// whether or not SINIT was asserted
        get_compare(wr_ack_queue, compare);
        comp_WR_ACK(pkt, compare);

        get_compare(wr_err_queue, compare); 
        comp_WR_ERR(pkt, compare);

        get_compare(rd_ack_queue, compare);
        comp_RD_ACK(pkt, compare);

        get_compare(rd_err_queue, compare);
        comp_RD_ERR(pkt, compare);
      
      	// TODO: increment, check data count and full/empty
      
      	// case: we reset last clock cycle
      	if (sinit_queue.size() > 0) begin
       		sinit_queue.pop_front();
              
          	// NEVER accepts a write or read if SINIT is asserted, even pass-thru
            comp_FULL(pkt, 1'b0);
            comp_EMPTY(pkt, 1'b1);
            comp_DATA_COUNT(pkt, 0);
            comp_DOUT(pkt, 0);
          
       	// case: we didn't reset last clock cycle
        end else if (!pkt.SINIT) begin
          	// COMPARE data, count, full, empty        	
          	if (rd_queue.size() > 0) begin
            	comp_DOUT(pkt, rd_queue.pop_front());
            end 
          
          	// these should be ready by the next rising edge of clk
          	comp_DATA_COUNT(pkt,wr_queue.size());
          
          	compare = (wr_queue.size() == global_constants::DEPTH) ? 1'b1 : 1'b0;
            comp_FULL(pkt, compare);
           
          	compare = (wr_queue.size() == 0) ? 1'b1 : 1'b0;
            comp_EMPTY(pkt, compare); 
          
          	/*
          	// simultaneous read and write operation
          	if (pkt.WR_EN && pkt.RD_EN) begin
              	rd_queue.push_back(pkt.DIN);
                wr_ack_queue.push_back(1'b1);
             	rd_ack_queue.push_back(1'b1);
              
            // normal read or write 
            // WRITE operation
            end else*/ if (pkt.WR_EN) begin
              if (wr_queue.size() < global_constants::DEPTH || pkt.) begin
                	wr_queue.push_back(pkt.DIN);
                	wr_ack_queue.push_back(1'b1);
            	end else begin
                	wr_err_queue.push_back(1'b1);
            	end
          
            // READ operation
            end //else 
            if (pkt.RD_EN) begin
              	if (wr_queue.size > 0) begin
                    rd_queue.push_back(wr_queue.pop_front());
                    rd_ack_queue.push_back(1'b1);
                end else begin
                    rd_err_queue.push_back(1'b1);
                end
            end
          
        // device reset
    	end //else if (pkt.SINIT) begin
      // TODO: BUG HERE? if we have two SINITs consecutively like at the beginning?
      	if (pkt.SINIT) begin
         	wr_queue.delete();
          	rd_queue.delete();
          
          	if (pkt.WR_EN) begin
              	wr_err_queue.push_back(1'b1);
            end
          
          	if (pkt.RD_EN) begin
              	rd_err_queue.push_back(1'b1);
            end         	
          
          	sinit_queue.push_back(1);
        end
	endfunction : write
       	
	
  
	// supporting functions
  	virtual function void print_pkt(packet pkt);
      	$display($time);
    	$display("PACKET RECEIVED AT MONITOR: ");
    	$display("WR_EN: %1b", pkt.WR_EN);
      	$display("DIN: %04b", pkt.DIN);
    	$display("RD_EN, %1b", pkt.RD_EN);
        $display("DOUT: %04b", pkt.DOUT);
       	$display("");
    endfunction : print_pkt
  
    virtual function void get_compare(inout logic queue[$], output logic compare);
      	if (queue.size() > 0 ) begin
            queue.pop_front();
        	compare = 1;
        end else begin
          	compare = 0;
        end
    endfunction : get_compare
    
  virtual function void comp_DATA_COUNT(packet pkt, logic [global_constants::COUNT_BITS-1:0] count);
		if (pkt.DATA_COUNT != count) begin
          `uvm_error("COUNT", $sformatf("DATA_COUNT is incorrect. Expected: %03b Actual: %03b", count, pkt.DATA_COUNT))
		end else begin
          `uvm_info("COUNT", $sformatf("DATA_COUNT correct. Expected: %03b Actual: %03b", count, pkt.DATA_COUNT), UVM_LOW)
		end
	endfunction : comp_DATA_COUNT

  virtual function void comp_DOUT(packet pkt, logic [global_constants::BUS_WIDTH-1:0] compare);
		if (pkt.DOUT != compare) begin
          `uvm_error("DOUT", $sformatf("Incorrect data received. Expected: %04b Actual: %b", compare, pkt.DOUT))
		end else begin
	                 `uvm_info("DOUT", $sformatf("Data received. Expected: %04b Actual: %b", 4'(compare), pkt.DOUT), UVM_LOW)
	    end 
	endfunction
	
  virtual function void comp_EMPTY(packet pkt, logic compare);
		if (pkt.EMPTY != compare) begin
          `uvm_error("EMPTY", $sformatf("Incorrect data received. Expected: %01b Actual: %b", compare, pkt.EMPTY))
		end else begin
          `uvm_info("EMPTY", $sformatf("Data received. Expected: %01b Actual: %b", 1'(compare), pkt.EMPTY), UVM_LOW)
	    end 
	endfunction

  virtual function void comp_FULL(packet pkt, logic compare);
		if (pkt.FULL != compare) begin
          `uvm_error("FULL", $sformatf("Incorrect data received. Expected: %01b Actual: %b", compare, pkt.FULL))
		end else begin
          `uvm_info("FULL", $sformatf("Data received. Expected: %01b Actual: %b", 1'(compare), pkt.FULL), UVM_LOW)
	    end 
	endfunction
	
  virtual function void comp_RD_ACK(packet pkt, logic compare);
		if (pkt.RD_ACK != compare) begin
	        	`uvm_error("RD_ACK", $sformatf("Incorrect RD_ACK received. Expected: %01b Actual: %01b", compare, pkt.RD_ACK))
		end else begin
	                 `uvm_info("RD_ACK", $sformatf("RD_ACK correct. Expected: %01b Actual: %b", 1'(compare), pkt.RD_ACK), UVM_LOW)
	    end 
	endfunction : comp_RD_ACK

  virtual function void comp_RD_ERR(packet pkt, logic compare);
		if (pkt.RD_ERR != compare) begin
	        	`uvm_error("RD_ERR", $sformatf("Incorrect RD_ERR received. Expected: %01b Actual: %01b", compare, pkt.RD_ERR))
		end else begin
	                 `uvm_info("RD_ERR", $sformatf("RD_ERR correct. Expected: %01b Actual: %b", 1'(compare), pkt.RD_ERR), UVM_LOW)
	    end 
	endfunction : comp_RD_ERR
	
  virtual function void comp_WR_ACK(packet pkt, logic compare);
		if (pkt.WR_ACK != compare) begin
	        	`uvm_error("WR_ACK", $sformatf("Incorrect WR_ACK received. Expected: %01b Actual: %01b", compare, pkt.WR_ACK))
		end else begin
	                 `uvm_info("WR_ACK", $sformatf("WR_ACK correct. Expected: %01b Actual: %b", 1'(compare), pkt.WR_ACK), UVM_LOW)
	    end 
	endfunction : comp_WR_ACK

  virtual function void comp_WR_ERR(packet pkt, logic compare);
		if (pkt.WR_ERR != compare) begin
	        	`uvm_error("WR_ERR", $sformatf("Incorrect WR_ERR received. Expected: %01b Actual: %01b", compare, pkt.WR_ERR))
		end else begin
	                 `uvm_info("WR_ERR", $sformatf("WR_ERR correct. Expected: %01b Actual: %b", 1'(compare), pkt.WR_ERR), UVM_LOW)
	    end 
	endfunction : comp_WR_ERR
endclass : scoreboard

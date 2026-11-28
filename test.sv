`timescale 1ns/1ps
module test;
  localparam BITS = 8;
  reg clk=0, reset=1, send=0, use_loopback=1, stimulus=1;
  reg [7:0] data_in=0;
  wire tx, tx_busy, rx_valid, framing_error;
  wire [7:0] data_out;
  wire rx = use_loopback ? tx : stimulus;
  circuit #(.CLOCKS_PER_BIT(BITS)) dut (.*);
  integer file, i, frames=0, errors=0, emitted=0;
  reg [7:0] received;

  task tick;
    begin
      #5; clk=1; #4;
      if (rx_valid) begin frames=frames+1; received=data_out; end
      if (framing_error) errors=errors+1;
      if (rx_valid && framing_error) $fatal(1,"Invalid status flags");
      #1; clk=0;
    end
  endtask

  task sample(input integer scenario, index, level, valid, error);
    begin
      if (emitted) $fwrite(file,",");
      $fwrite(file,"[%0d,%0d,%0d,%0d,%0d]",scenario,index,level,valid,error);
      emitted=emitted+1;
    end
  endtask

  task loop_frame(input integer value, scenario);
    reg [9:0] reference;
    integer b, t, prior;
    begin
      prior=frames; reference={1'b1,value[7:0],1'b0}; data_in=value;
      send=1; tick(); send=0;
      for (b=0; b<10; b=b+1) begin
        for (t=0;t<BITS;t=t+1) begin
          if (tx !== reference[b] || tx_busy !== 1'b1)
            $fatal(1,"TX bit or duration mismatch for byte %0d bit %0d",value,b);
          if (t==BITS/2 && scenario>=0) sample(scenario,b,tx,0,0);
          tick();
        end
      end
      if (tx_busy !== 0 || tx !== 1) $fatal(1,"TX did not return to idle");
      if (frames!=prior+1 || received!==value[7:0] || errors!=0)
        $fatal(1,"Loopback mismatch for byte %0d",value);
      if (scenario>=0) sample(scenario,10,tx,1,0);
    end
  endtask

  task external_frame(input [7:0] value, input integer good_stop, scenario);
    integer b,t, prior_errors, prior_frames;
    reg [9:0] reference;
    begin
      prior_errors=errors; prior_frames=frames;
      reference={good_stop[0],value,1'b0};
      for (b=0;b<10;b=b+1) begin
        stimulus=reference[b];
        for (t=0;t<BITS;t=t+1) tick();
        if (scenario>=0) sample(scenario,b,stimulus,frames>prior_frames,errors>prior_errors);
      end
      if (good_stop) begin
        if (frames!=prior_frames+1 || received!==value || errors!=prior_errors)
          $fatal(1,"Back-to-back RX frame mismatch");
      end else if (errors!=prior_errors+1 || frames!=prior_frames)
        $fatal(1,"Invalid stop bit was not rejected");
    end
  endtask

  initial begin
    $dumpfile("trace.vcd"); $dumpvars(0,test);
    file=$fopen("vectors.json","w");
    if (!file) $fatal(1,"Cannot open vectors.json");
    $fwrite(file,"[");
    tick(); reset=0;
    for(i=0;i<256;i=i+1)
      loop_frame(i,i==0 ? 0 : i==165 ? 1 : -1);
    use_loopback=0;
    external_frame(8'h96,1,-1); external_frame(8'h2d,1,-1);
    external_frame(8'h53,0,2);
    stimulus=1; repeat (12) tick();
    $fdisplay(file,"]"); $fclose(file);
    $display("PASS: 256 loopback bytes, two contiguous RX frames, and one invalid stop bit");
    $finish;
  end
endmodule

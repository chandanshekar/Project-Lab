library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity tb_time_date_disp is
end tb_time_date_disp;

architecture Behavioral of tb_time_date_disp is

    
    component time_date_disp is
        Port (
            clk             : in  STD_LOGIC;
            reset           : in  STD_LOGIC;
            show_date       : in  STD_LOGIC;
            de_set          : in  STD_LOGIC;
            minute_rollover : in  STD_LOGIC;
            disp_time       : out STD_LOGIC;
            disp_date       : out STD_LOGIC;
            dcf_tag         : out STD_LOGIC
        );
    end component;

    
    constant CLK_PERIOD : time := 100 us;

    -- Signals
    signal clk             : std_logic := '0';
    signal reset           : std_logic := '0';
    signal show_date       : std_logic := '0';
    signal de_set          : std_logic := '0';
    signal minute_rollover : std_logic := '0';
    signal disp_time       : std_logic;
    signal disp_date       : std_logic;
    signal dcf_tag         : std_logic;

    
    procedure pulse_1clk(
        signal clk_s : in  std_logic;
        signal sig_s : out std_logic
    ) is
    begin
        wait until rising_edge(clk_s);
        sig_s <= '1';
        wait until rising_edge(clk_s);
        sig_s <= '0';
        wait until rising_edge(clk_s);
    end procedure;

begin

   
    UUT: time_date_disp
        port map (
            clk             => clk,
            reset           => reset,
            show_date       => show_date,
            de_set          => de_set,
            minute_rollover => minute_rollover,
            disp_time       => disp_time,
            disp_date       => disp_date,
            dcf_tag         => dcf_tag
        );

   
    clk_process: process
    begin
        clk <= '0';
        wait for CLK_PERIOD/2;
        clk <= '1';
        wait for CLK_PERIOD/2;
    end process;


    stim_proc: process
    begin
       
        
        
        report "TEST 1: Reset will clears DCF tag";
        reset <= '1';
        wait for CLK_PERIOD * 5;
        reset <= '0';
        wait for CLK_PERIOD * 2;
        
        assert dcf_tag = '0' report "FAIL: dcf_tag not cleared on reset" severity error;
        report "TEST 1 PASSED: dcf_tag='0' after reset";

       
        report "TEST 2: Time page selection to show_date='0' ";
        show_date <= '0';
        wait for CLK_PERIOD * 2;
        
        assert disp_time = '1' report "FAIL: disp_time not '1'" severity error;
        assert disp_date = '0' report "FAIL: disp_date not '0'" severity error;
        report "TEST 2 PASSED: disp_time='1', disp_date='0'";

       
        report "TEST 3: Date page selection to show_date='1' ";
        show_date <= '1';
        wait for CLK_PERIOD * 2;
        
        assert disp_time = '0' report "FAIL: disp_time not '0'" severity error;
        assert disp_date = '1' report "FAIL: disp_date not '1'" severity error;
        report "TEST 3 PASSED: disp_time='0', disp_date='1'";

      
        show_date <= '0';
        wait for CLK_PERIOD * 2;

        
        report "TEST 4: DCF sync sets dcf_tag on Time page";
        assert dcf_tag = '0' report "PRE-CHECK: dcf_tag should be 0" severity error;
        
        pulse_1clk(clk, de_set);
        
        assert dcf_tag = '1' report "FAIL: dcf_tag not set after de_set" severity error;
        report "TEST 4 PASSED: dcf_tag='1' after DCF sync";

        report "TEST 5: DCF tag persists";
        wait for CLK_PERIOD * 100;
        
        assert dcf_tag = '1' report "FAIL: dcf_tag does not persisting" severity error;
        report "TEST 5 PASSED: dcf_tag persists across time";

        report "TEST 6: DCF tag hidden on Date page";
        show_date <= '1';
        wait for CLK_PERIOD * 2;
        
        assert dcf_tag = '0' report "FAIL: dcf_tag visible on Date page" severity error;
        report "TEST 6 PASSED: dcf_tag='0' on Date page ";

      
        report "TEST 7: DCF tag reappears on Time page";
        show_date <= '0';
        wait for CLK_PERIOD * 2;
        
        assert dcf_tag = '1' report "FAIL: dcf_tag not restored on Time page" severity error;
        report "TEST 7 PASSED: dcf_tag='1' back on Time page";

        
        report "TEST 8: Minute rollover clears DCF tag";
        
        pulse_1clk(clk, minute_rollover);
        
        assert dcf_tag = '0' report "FAIL: dcf_tag not cleared by minute_rollover" severity error;
        report "TEST 8 PASSED: dcf_tag='0' after minute rollover";

      
        report "TEST 9: DCF tag stays cleared";
        wait for CLK_PERIOD * 100;
        
        assert dcf_tag = '0' report "FAIL: dcf_tag unexpectedly set" severity error;
        report "TEST 9 PASSED: dcf_tag remains '0'";

      
        report "TEST 10: Minute rollover without prior sync (already cleared)";
        pulse_1clk(clk, minute_rollover);
        wait for CLK_PERIOD * 2;
        
        pulse_1clk(clk, minute_rollover);
        assert dcf_tag = '0' report "FAIL: dcf_tag should still be 0" severity error;
        report "TEST 10 PASSED: Rollover on cleared tag stays cleared";

     
       
        wait;
    end process;

end Behavioral;
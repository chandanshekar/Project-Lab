

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx leaf cells in this code.
--library UNISIM;
--use UNISIM.VComponents.all;


entity time_date_disp is
    Port (
        clk             : in  STD_LOGIC;
        reset           : in  STD_LOGIC;

        
        show_date       : in  STD_LOGIC;  -- 1 = DATE page active, 0 = TIME page active

        de_set          : in  STD_LOGIC;
        minute_rollover : in  STD_LOGIC;

        -- outputs to display on to the LED
        disp_time       : out STD_LOGIC;
        disp_date       : out STD_LOGIC;
        dcf_tag         : out STD_LOGIC
    );
end time_date_disp;

architecture Behavioral of time_date_disp is

    signal dcf_tag_latch : std_logic := '0';

begin

    process(clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                dcf_tag_latch <= '0';
            else
                -- DCF tag latch is set on valid DCF frame, and stays there before clearing on next minute rollover
                if de_set = '1' then
                    dcf_tag_latch <= '1';
                elsif minute_rollover = '1' then
                    dcf_tag_latch <= '0';
                end if;
            end if;
        end if;
    end process;

    -- display selection is purely driven by global FSM
    disp_time <= not show_date;
    disp_date <= show_date;

    -- show DCF tag only next to TIME display and not on DATE Display
    dcf_tag   <= dcf_tag_latch when show_date = '0' else '0';

end Behavioral;



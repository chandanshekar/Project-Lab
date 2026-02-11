----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 01/30/2026 09:35:20 PM
-- Design Name: 
-- Module Name: clk_2hz_generator - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
-- 
-- Revision:
-- Revision 0.01 - File Created
-- Additional Comments:
-- 
----------------------------------------------------------------------------------


library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx leaf cells in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

entity clk_2hz_generator is
    Port ( clk : in STD_LOGIC;
           reset : in STD_LOGIC;
           en_10 : in STD_LOGIC;
           snooze_act : in STD_LOGIC;
           clk_2hz : out STD_LOGIC);
end clk_2hz_generator;

architecture Behavioral of clk_2hz_generator is
    signal count  : unsigned(2 downto 0) := (others => '0'); -- 0..4
    signal blink  : std_logic := '0';

begin
    clk_2hz <= blink;
    
    process(clk)
  begin
    if rising_edge(clk) then

      if reset = '1' then
        count <= (others => '0');
        blink <= '0';

      elsif snooze_act = '1' then
        if en_10 = '1' then
          if count = 4 then
            count <= (others => '0'); -- reached 0-4 pulses
            blink <= not blink;       -- toggle
          else
            count <= count + 1;       -- increment count
          end if;
        end if;

      else
        -- if snooze is not active no blinking required
        count <= (others => '0');
        blink <= '0';
      end if;

    end if;
  end process;
    


end Behavioral;
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity lcd_ctrl is
  generic (
    LINE_LEN : integer := 20
  );
  port (
    clk   : in  std_logic;
    reset : in  std_logic;

    line0 : in  std_logic_vector(8*LINE_LEN-1 downto 0);
    line1 : in  std_logic_vector(8*LINE_LEN-1 downto 0);
    line2 : in  std_logic_vector(8*LINE_LEN-1 downto 0);
    line3 : in  std_logic_vector(8*LINE_LEN-1 downto 0);

    lcd_en   : out std_logic;
    lcd_rw   : out std_logic;
    lcd_rs   : out std_logic;
    lcd_data : out std_logic_vector(7 downto 0)
  );
end lcd_ctrl;

architecture Behavioral of lcd_ctrl is

  -- 10kHz clock => 100us per tick
  constant CMD_DELAY_TICKS   : integer := 10;   -- 1ms
  constant LONG_DELAY_TICKS  : integer := 50;   -- 5ms (clear/home safe)
  constant PWRUP_DELAY_TICKS : integer := 200;  -- 20ms initial wait

  constant DDRAM_LINE0 : std_logic_vector(7 downto 0) := x"80";
  constant DDRAM_LINE1 : std_logic_vector(7 downto 0) := x"C0";
  constant DDRAM_LINE2 : std_logic_vector(7 downto 0) := x"94"; -- common 20x4
  constant DDRAM_LINE3 : std_logic_vector(7 downto 0) := x"D4"; -- common 20x4

  constant MAX_DELAY_TICKS : integer := PWRUP_DELAY_TICKS;

  type state_type is (
    S_RESET,
    S_PWRUP_WAIT,

    S_INIT_FUNCSET,    S_INIT_FUNCSET_WAIT,
    S_INIT_DISPLAYON,  S_INIT_DISPLAYON_WAIT,
    S_INIT_CLEAR,      S_INIT_CLEAR_WAIT,
    S_INIT_ENTRYMODE,  S_INIT_ENTRYMODE_WAIT,

    S_IDLE,

    S_SET_DDRAM0, S_SET_DDRAM0_WAIT,
    S_WRITE0, S_WRITE0_WAIT, S_INC0,

    S_SET_DDRAM1, S_SET_DDRAM1_WAIT,
    S_WRITE1, S_WRITE1_WAIT, S_INC1,

    S_SET_DDRAM2, S_SET_DDRAM2_WAIT,
    S_WRITE2, S_WRITE2_WAIT, S_INC2,

    S_SET_DDRAM3, S_SET_DDRAM3_WAIT,
    S_WRITE3, S_WRITE3_WAIT, S_INC3
  );

  signal state : state_type := S_RESET;

  -- delay timer
  signal tick_cnt      : integer range 0 to MAX_DELAY_TICKS := 0;
  signal tick_cnt_load : integer range 0 to MAX_DELAY_TICKS := 0;
  signal tick_cnt_en   : std_logic := '0';
  signal timer_done    : std_logic := '0';

  -- LCD registered outputs
  signal lcd_en_r   : std_logic := '0';
  signal lcd_rw_r   : std_logic := '0';
  signal lcd_rs_r   : std_logic := '0';
  signal lcd_data_r : std_logic_vector(7 downto 0) := (others => '0');

  -- indices for each line
  signal idx0 : integer range 0 to LINE_LEN := 0;
  signal idx1 : integer range 0 to LINE_LEN := 0;
  signal idx2 : integer range 0 to LINE_LEN := 0;
  signal idx3 : integer range 0 to LINE_LEN := 0;

  -- Extract character at position idx from a line
  -- LINE_LEN must be 20 for this to work correctly
  function char_at(line : std_logic_vector; idx : integer) return std_logic_vector is
    variable res : std_logic_vector(7 downto 0);
  begin
    case idx is
      when 0  => res := line(  7 downto   0);
      when 1  => res := line( 15 downto   8);
      when 2  => res := line( 23 downto  16);
      when 3  => res := line( 31 downto  24);
      when 4  => res := line( 39 downto  32);
      when 5  => res := line( 47 downto  40);
      when 6  => res := line( 55 downto  48);
      when 7  => res := line( 63 downto  56);
      when 8  => res := line( 71 downto  64);
      when 9  => res := line( 79 downto  72);
      when 10 => res := line( 87 downto  80);
      when 11 => res := line( 95 downto  88);
      when 12 => res := line(103 downto  96);
      when 13 => res := line(111 downto 104);
      when 14 => res := line(119 downto 112);
      when 15 => res := line(127 downto 120);
      when 16 => res := line(135 downto 128);
      when 17 => res := line(143 downto 136);
      when 18 => res := line(151 downto 144);
      when 19 => res := line(159 downto 152);
      when others => res := x"20"; -- space for out of range
    end case;
    return res;
  end function;

begin

  lcd_en   <= lcd_en_r;
  lcd_rw   <= lcd_rw_r;
  lcd_rs   <= lcd_rs_r;
  lcd_data <= lcd_data_r;

  --------------------------------------------------------------------------
  -- Timer (ONLY place that updates tick_cnt)
  --------------------------------------------------------------------------
  timer_proc : process(clk)
  begin
    if rising_edge(clk) then
      if reset='1' then
        tick_cnt   <= 0;
        timer_done <= '0';
      else
        if tick_cnt_en='1' then
          tick_cnt   <= tick_cnt_load;
          timer_done <= '0';
        elsif tick_cnt > 0 then
          tick_cnt <= tick_cnt - 1;
          if tick_cnt = 1 then
            timer_done <= '1';
          else
            timer_done <= '0';
          end if;
        else
          timer_done <= '1';
        end if;
      end if;
    end if;
  end process;

  --------------------------------------------------------------------------
  -- FSM
  --------------------------------------------------------------------------
  fsm_proc : process(clk)
  begin
    if rising_edge(clk) then
      if reset='1' then
        state         <= S_RESET;
        lcd_en_r      <= '0';
        lcd_rw_r      <= '0';
        lcd_rs_r      <= '0';
        lcd_data_r    <= (others => '0');
        idx0          <= 0;
        idx1          <= 0;
        idx2          <= 0;
        idx3          <= 0;
        tick_cnt_en   <= '0';
        tick_cnt_load <= 0;

      else
        -- defaults
        lcd_en_r    <= '0';
        lcd_rw_r    <= '0';  -- write-only always
        tick_cnt_en <= '0';

        case state is

          when S_RESET =>
            idx0 <= 0; idx1 <= 0; idx2 <= 0; idx3 <= 0;
            tick_cnt_load <= PWRUP_DELAY_TICKS;
            tick_cnt_en   <= '1';
            state         <= S_PWRUP_WAIT;

          when S_PWRUP_WAIT =>
            if timer_done='1' then
              state <= S_INIT_FUNCSET;
            end if;

          -- init: 0x38
          when S_INIT_FUNCSET =>
            lcd_rs_r      <= '0';
            lcd_data_r    <= x"38";
            lcd_en_r      <= '1';
            tick_cnt_load <= CMD_DELAY_TICKS;
            tick_cnt_en   <= '1';
            state         <= S_INIT_FUNCSET_WAIT;

          when S_INIT_FUNCSET_WAIT =>
            if timer_done='1' then state <= S_INIT_DISPLAYON; end if;

          -- init: 0x0C
          when S_INIT_DISPLAYON =>
            lcd_rs_r      <= '0';
            lcd_data_r    <= x"0C";
            lcd_en_r      <= '1';
            tick_cnt_load <= CMD_DELAY_TICKS;
            tick_cnt_en   <= '1';
            state         <= S_INIT_DISPLAYON_WAIT;

          when S_INIT_DISPLAYON_WAIT =>
            if timer_done='1' then state <= S_INIT_CLEAR; end if;

          -- init: 0x01 (long)
          when S_INIT_CLEAR =>
            lcd_rs_r      <= '0';
            lcd_data_r    <= x"01";
            lcd_en_r      <= '1';
            tick_cnt_load <= LONG_DELAY_TICKS;
            tick_cnt_en   <= '1';
            state         <= S_INIT_CLEAR_WAIT;

          when S_INIT_CLEAR_WAIT =>
            if timer_done='1' then state <= S_INIT_ENTRYMODE; end if;

          -- init: 0x06
          when S_INIT_ENTRYMODE =>
            lcd_rs_r      <= '0';
            lcd_data_r    <= x"06";
            lcd_en_r      <= '1';
            tick_cnt_load <= CMD_DELAY_TICKS;
            tick_cnt_en   <= '1';
            state         <= S_INIT_ENTRYMODE_WAIT;

          when S_INIT_ENTRYMODE_WAIT =>
            if timer_done='1' then state <= S_IDLE; end if;

          when S_IDLE =>
            state <= S_SET_DDRAM0;

          -- ---------------- line 0 ----------------
          when S_SET_DDRAM0 =>
            lcd_rs_r      <= '0';
            lcd_data_r    <= DDRAM_LINE0;
            lcd_en_r      <= '1';
            tick_cnt_load <= CMD_DELAY_TICKS;
            tick_cnt_en   <= '1';
            idx0          <= 0;
            state         <= S_SET_DDRAM0_WAIT;

          when S_SET_DDRAM0_WAIT =>
            if timer_done='1' then state <= S_WRITE0; end if;

          when S_WRITE0 =>
            if idx0 < LINE_LEN then
              lcd_rs_r      <= '1';
              lcd_data_r    <= char_at(line0, idx0);
              lcd_en_r      <= '1';
              tick_cnt_load <= CMD_DELAY_TICKS;
              tick_cnt_en   <= '1';
              state         <= S_WRITE0_WAIT;
            else
              state <= S_SET_DDRAM1;
            end if;

          when S_WRITE0_WAIT =>
            if timer_done='1' then state <= S_INC0; end if;

          when S_INC0 =>
            if idx0 < LINE_LEN then idx0 <= idx0 + 1; end if;
            state <= S_WRITE0;

          -- ---------------- line 1 ----------------
          when S_SET_DDRAM1 =>
            lcd_rs_r      <= '0';
            lcd_data_r    <= DDRAM_LINE1;
            lcd_en_r      <= '1';
            tick_cnt_load <= CMD_DELAY_TICKS;
            tick_cnt_en   <= '1';
            idx1          <= 0;
            state         <= S_SET_DDRAM1_WAIT;

          when S_SET_DDRAM1_WAIT =>
            if timer_done='1' then state <= S_WRITE1; end if;

          when S_WRITE1 =>
            if idx1 < LINE_LEN then
              lcd_rs_r      <= '1';
              lcd_data_r    <= char_at(line1, idx1);
              lcd_en_r      <= '1';
              tick_cnt_load <= CMD_DELAY_TICKS;
              tick_cnt_en   <= '1';
              state         <= S_WRITE1_WAIT;
            else
              state <= S_SET_DDRAM2;
            end if;

          when S_WRITE1_WAIT =>
            if timer_done='1' then state <= S_INC1; end if;

          when S_INC1 =>
            if idx1 < LINE_LEN then idx1 <= idx1 + 1; end if;
            state <= S_WRITE1;

          -- ---------------- line 2 ----------------
          when S_SET_DDRAM2 =>
            lcd_rs_r      <= '0';
            lcd_data_r    <= DDRAM_LINE2;
            lcd_en_r      <= '1';
            tick_cnt_load <= CMD_DELAY_TICKS;
            tick_cnt_en   <= '1';
            idx2          <= 0;
            state         <= S_SET_DDRAM2_WAIT;

          when S_SET_DDRAM2_WAIT =>
            if timer_done='1' then state <= S_WRITE2; end if;

          when S_WRITE2 =>
            if idx2 < LINE_LEN then
              lcd_rs_r      <= '1';
              lcd_data_r    <= char_at(line2, idx2);
              lcd_en_r      <= '1';
              tick_cnt_load <= CMD_DELAY_TICKS;
              tick_cnt_en   <= '1';
              state         <= S_WRITE2_WAIT;
            else
              state <= S_SET_DDRAM3;
            end if;

          when S_WRITE2_WAIT =>
            if timer_done='1' then state <= S_INC2; end if;

          when S_INC2 =>
            if idx2 < LINE_LEN then idx2 <= idx2 + 1; end if;
            state <= S_WRITE2;

          -- ---------------- line 3 ----------------
          when S_SET_DDRAM3 =>
            lcd_rs_r      <= '0';
            lcd_data_r    <= DDRAM_LINE3;
            lcd_en_r      <= '1';
            tick_cnt_load <= CMD_DELAY_TICKS;
            tick_cnt_en   <= '1';
            idx3          <= 0;
            state         <= S_SET_DDRAM3_WAIT;

          when S_SET_DDRAM3_WAIT =>
            if timer_done='1' then state <= S_WRITE3; end if;

          when S_WRITE3 =>
            if idx3 < LINE_LEN then
              lcd_rs_r      <= '1';
              lcd_data_r    <= char_at(line3, idx3);
              lcd_en_r      <= '1';
              tick_cnt_load <= CMD_DELAY_TICKS;
              tick_cnt_en   <= '1';
              state         <= S_WRITE3_WAIT;
            else
              state <= S_IDLE;
            end if;

          when S_WRITE3_WAIT =>
            if timer_done='1' then state <= S_INC3; end if;

          when S_INC3 =>
            if idx3 < LINE_LEN then idx3 <= idx3 + 1; end if;
            state <= S_WRITE3;

          when others =>
            state <= S_RESET;

        end case;
      end if;
    end if;
  end process;

end Behavioral;